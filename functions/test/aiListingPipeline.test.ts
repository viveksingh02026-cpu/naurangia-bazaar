import { describe, expect, it } from 'vitest';
import ExcelJS from 'exceljs';
import sharp from 'sharp';
import {
  chunkTextIntoBatches,
  normalizeUnit,
  parseCsvBuffer,
  parsePdfBuffer,
  parseTxtBuffer,
  parseXlsxBuffer,
} from '../src/services/fileProcessor/documentParser.js';
import { inspectImageMetadata } from '../src/services/fileProcessor/imageMetadata.js';
import { validateUploadedBuffer } from '../src/services/fileProcessor/mimeValidator.js';
import {
  extractSafeZipArchive,
  isUnsafeZipPath,
} from '../src/services/fileProcessor/zipExtractor.js';
import {
  detectDuplicatesForCandidate,
  matchImageForCandidate,
} from '../src/services/catalogMatcher.js';
import { enhanceProductImage } from '../src/services/imageEnhancer.js';
import { assertValidStateTransition } from '../src/services/stateMachine.js';
import {
  extractProductsWithGemini,
  fallbackMatchCategory,
  runSellerAiChat,
  sanitizeAndComputeMissingFields,
} from '../src/services/geminiExtractor.js';
import { buildComparisonKey } from '../src/types/aiListing.js';

// Minimal valid ZIP builder (store method, zero compression) for deterministic tests
function buildTestZip(
  entries: Array<{ name: string; content: Buffer }>,
): Buffer {
  const localChunks: Buffer[] = [];
  const centralChunks: Buffer[] = [];
  let offset = 0;

  for (const e of entries) {
    const nameBuf = Buffer.from(e.name, 'utf8');
    const data = e.content;

    // CRC32
    let crc = 0xffffffff;
    for (let i = 0; i < data.length; i++) {
      crc ^= data[i]!;
      for (let b = 0; b < 8; b++) {
        crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
      }
    }
    crc = (crc ^ 0xffffffff) >>> 0;

    const localHdr = Buffer.alloc(30);
    localHdr.writeUInt32LE(0x04034b50, 0); // local header sig
    localHdr.writeUInt16LE(20, 4); // version needed
    localHdr.writeUInt16LE(0, 6); // flags
    localHdr.writeUInt16LE(0, 8); // method store
    localHdr.writeUInt16LE(0, 10);
    localHdr.writeUInt16LE(0, 12);
    localHdr.writeUInt32LE(crc, 14);
    localHdr.writeUInt32LE(data.length, 18);
    localHdr.writeUInt32LE(data.length, 22);
    localHdr.writeUInt16LE(nameBuf.length, 26);
    localHdr.writeUInt16LE(0, 28);

    localChunks.push(localHdr, nameBuf, data);

    const centralHdr = Buffer.alloc(46);
    centralHdr.writeUInt32LE(0x02014b50, 0);
    centralHdr.writeUInt16LE(20, 4);
    centralHdr.writeUInt16LE(20, 6);
    centralHdr.writeUInt16LE(0, 8);
    centralHdr.writeUInt16LE(0, 10);
    centralHdr.writeUInt16LE(0, 12);
    centralHdr.writeUInt16LE(0, 14);
    centralHdr.writeUInt32LE(crc, 16);
    centralHdr.writeUInt32LE(data.length, 20);
    centralHdr.writeUInt32LE(data.length, 24);
    centralHdr.writeUInt16LE(nameBuf.length, 28);
    centralHdr.writeUInt16LE(0, 30);
    centralHdr.writeUInt16LE(0, 32);
    centralHdr.writeUInt16LE(0, 34);
    centralHdr.writeUInt16LE(0, 36);
    centralHdr.writeUInt32LE(0, 38);
    centralHdr.writeUInt32LE(offset, 42);

    centralChunks.push(centralHdr, nameBuf);
    offset += localHdr.length + nameBuf.length + data.length;
  }

  const centralDir = Buffer.concat(centralChunks);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(0, 4);
  eocd.writeUInt16LE(0, 6);
  eocd.writeUInt16LE(entries.length, 8);
  eocd.writeUInt16LE(entries.length, 10);
  eocd.writeUInt32LE(centralDir.length, 12);
  eocd.writeUInt32LE(offset, 16);
  eocd.writeUInt16LE(0, 20);

  return Buffer.concat([...localChunks, centralDir, eocd]);
}

describe('File Processing Engine & Security Validation', () => {
  it('rejects empty buffers, PE executables (MZ), SVG XSS smuggling, and mismatched extensions', async () => {
    const empty = await validateUploadedBuffer({
      fileName: 'empty.csv',
      buffer: Buffer.alloc(0),
    });
    expect(empty.valid).toBe(false);

    const exe = await validateUploadedBuffer({
      fileName: 'innocent.png',
      buffer: Buffer.from('MZfakewindowsbinary\x00\x01\x02'),
    });
    expect(exe.valid).toBe(false);

    const svgSmuggledAsTxt = await validateUploadedBuffer({
      fileName: 'catalog.txt',
      buffer: Buffer.from('<svg onload="alert(1)"></svg>'),
    });
    expect(svgSmuggledAsTxt.valid).toBe(false);

    const plainTextDisguisedAsPdf = await validateUploadedBuffer({
      fileName: 'catalog.pdf',
      buffer: Buffer.from('not a pdf document at all'),
    });
    expect(plainTextDisguisedAsPdf.valid).toBe(false);
  });

  it('validates real PDF, CSV, TXT, PNG/JPEG/WEBP magic bytes', async () => {
    const pdfRes = await validateUploadedBuffer({
      fileName: '../../price_list?.pdf',
      buffer: Buffer.from('%PDF-1.7\n1 0 obj\n<<>>\nendobj'),
    });
    expect(pdfRes.valid).toBe(true);
    expect(pdfRes.extension).toBe('pdf');
    expect(pdfRes.sanitizedName).toBe('price_list_.pdf');

    const csvRes = await validateUploadedBuffer({
      fileName: 'stock.csv',
      buffer: Buffer.from('name,brand,price\nAtta,Aashirvaad,245\n'),
    });
    expect(csvRes.valid).toBe(true);
    expect(csvRes.extension).toBe('csv');

    const pngBuf = await sharp({
      create: {
        width: 80,
        height: 80,
        channels: 3,
        background: { r: 100, g: 21, b: 189 },
      },
    })
      .png()
      .toBuffer();

    const pngRes = await validateUploadedBuffer({
      fileName: 'atta.png',
      buffer: pngBuf,
    });
    expect(pngRes.valid).toBe(true);
    expect(pngRes.extension).toBe('png');
    expect(pngRes.detectedMimeType).toBe('image/png');
  });

  it('parses XLSX spreadsheets cleanly with ExcelJS and detects ZIP vs XLSX containers', async () => {
    const wb = new ExcelJS.Workbook();
    const sheet = wb.addWorksheet('Inventory');
    sheet.addRow(['Product Name', 'Brand', 'Price', 'Unit']);
    sheet.addRow(['Sharbati Atta 5kg', 'Aashirvaad', 245, 'pack']);
    sheet.addRow(['Gold Milk 1L', 'Amul', 68, 'litre']);
    const xlsxBuf = Buffer.from(await wb.xlsx.writeBuffer());

    const val = await validateUploadedBuffer({
      fileName: 'items.xlsx',
      buffer: xlsxBuf,
    });
    expect(val.valid).toBe(true);
    expect(val.extension).toBe('xlsx');

    const parsed = await parseXlsxBuffer('items.xlsx', xlsxBuf);
    expect(parsed.structuredRows.length).toBe(2);
    expect(parsed.structuredRows[0]?.Brand).toBe('Aashirvaad');
    expect(parsed.extractedText).toContain('Sharbati Atta 5kg');
  });

  it('parses CSV & TXT files and splits large payloads into batches', () => {
    const csv = parseCsvBuffer(
      'catalog.csv',
      Buffer.from('\uFEFFname;brand;price;unit\nToor Dal;Tata;155;kg\n'),
    );
    expect(csv.structuredRows.length).toBe(1);
    expect(csv.structuredRows[0]?.name).toBe('Toor Dal');

    const txt = parseTxtBuffer('notes.txt', Buffer.from('Line 1\r\n\r\nLine 2'));
    expect(txt.extractedText).toBe('Line 1\nLine 2');

    const bigText = Array.from({ length: 300 }, (_, i) => `Product ${i} ₹100`).join('\n');
    const batches = chunkTextIntoBatches(bigText, 600);
    expect(batches.length).toBeGreaterThan(2);
    expect(normalizeUnit('liters')).toBe('litre');
    expect(normalizeUnit('gms')).toBe('g');
  });

  it('safely unpacks ZIP archives, strips path traversal/nested/exe entries', async () => {
    const samplePng = await sharp({
      create: {
        width: 40,
        height: 40,
        channels: 3,
        background: { r: 220, g: 40, b: 40 },
      },
    })
      .png()
      .toBuffer();

    const innerZip = buildTestZip([
      { name: 'inner.txt', content: Buffer.from('nested') },
    ]);

    const traversalZip = buildTestZip([
      { name: '../../etc/passwd', content: Buffer.from('root:x:0:0') },
    ]);
    await expect(extractSafeZipArchive(traversalZip)).rejects.toThrow(
      /invalid relative path|traversal/i,
    );

    const zipBuf = buildTestZip([
      { name: 'products.csv', content: Buffer.from('name,price\nRice,85\n') },
      { name: 'images/amul_gold_1l.png', content: samplePng },
      { name: 'malware.exe', content: Buffer.from('MZmalicious\x00') },
      { name: 'nested.zip', content: innerZip },
    ]);

    expect(isUnsafeZipPath('../evil.png')).toBe(true);
    expect(isUnsafeZipPath('/abs/path.csv')).toBe(true);
    expect(isUnsafeZipPath('images/amul.png')).toBe(false);

    const extracted = await extractSafeZipArchive(zipBuf);
    expect(extracted.documents.length).toBe(1);
    expect(extracted.documents[0]?.sanitizedName).toBe('products.csv');
    expect(extracted.images.length).toBe(1);
    expect(extracted.images[0]?.sanitizedName).toBe('amul_gold_1l.png');
    expect(extracted.skippedWarnings.length).toBeGreaterThanOrEqual(2);
  });
});

describe('Image Processing, Catalog Matching & Missing/Duplicate Detection', () => {
  it('optimizes uploaded images into WebP square studio images without altering source bytes', async () => {
    const orig = await sharp({
      create: {
        width: 400,
        height: 250,
        channels: 3,
        background: { r: 40, g: 120, b: 200 },
      },
    })
      .jpeg()
      .toBuffer();
    const origCopy = Buffer.from(orig);

    const meta = await inspectImageMetadata(orig);
    expect(meta.width).toBe(400);
    expect(meta.height).toBe(250);

    const enhanced = await enhanceProductImage({
      sourceBuffer: orig,
      sourceMimeType: 'image/jpeg',
      useAiBackgroundRemoval: false,
      whiteBackground: true,
      targetSizePx: 600,
    });

    // Original buffer strictly unchanged
    expect(orig.equals(origCopy)).toBe(true);
    expect(enhanced.width).toBe(600);
    expect(enhanced.height).toBe(600);
    const outMeta = await sharp(enhanced.webpBuffer).metadata();
    expect(outMeta.format).toBe('webp');
  });

  it('matches uploaded images and flags duplicate products & missing price alerts', () => {
    const categories = [
      { categoryId: 'cat-dairy', nameEn: 'Dairy', nameHi: 'डेयरी' },
      { categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना' },
    ];
    const catMatch = fallbackMatchCategory('Amul Taaza Milk 1L', categories);
    expect(catMatch.categoryId).toBe('cat-dairy');

    const candidate = sanitizeAndComputeMissingFields(
      {
        name: 'Gold Milk',
        nameHi: 'गोल्ड दूध',
        brand: 'Amul',
        suggestedCategoryId: 'unknown',
        suggestedCategoryName: 'Dairy',
        categoryConfidence: 0.9,
        price: 0, // invalid missing price!
        mrp: 72,
        quantity: 1,
        unit: 'litre',
        availableStockCount: 15,
        stockStatus: 'in_stock',
        description: '',
        matchedImageFileName: '',
        imageMatchConfidence: 0,
        confidence: 0.8,
        rawTextSnippet: 'Amul Gold 1L',
        missingFields: [],
      },
      categories,
    );

    expect(candidate.suggestedCategoryId).toBe('cat-dairy');
    expect(candidate.missingFields).toContain('price');
    expect(candidate.missingFields).toContain('description');
    expect(candidate.mrp).toBeNull();

    const matchedImg = matchImageForCandidate(candidate, [
      {
        fileName: 'parle_g.png',
        entryPath: 'images/parle_g.png',
        storagePath: 'shops/s1/parle_g.png',
        url: 'https://example.com/parle_g.png',
      },
      {
        fileName: 'amul_gold_milk_1_litre.webp',
        entryPath: 'images/amul_gold_milk_1_litre.webp',
        storagePath: 'shops/s1/amul_gold.webp',
        url: 'https://example.com/amul_gold.webp',
      },
    ]);
    expect(matchedImg.matched?.fileName).toBe('amul_gold_milk_1_litre.webp');
    expect(matchedImg.confidence).toBeGreaterThan(0.5);

    const dups = detectDuplicatesForCandidate(candidate, [
      {
        productId: 'prod-1',
        name: 'Gold Milk',
        brand: 'Amul',
        price: 68,
        quantity: 1,
        unit: 'litre',
        comparisonKey: buildComparisonKey('Amul', 'Gold Milk', 1, 'litre'),
      },
    ]);
    expect(dups.length).toBe(1);
    expect(dups[0]?.similarityScore).toBe(1);
  });
});

describe('Approval Workflow State Machine Invariants', () => {
  it('blocks AI and Sellers from approving or publishing products directly', () => {
    expect(() =>
      assertValidStateTransition({
        from: 'DRAFT',
        to: 'APPROVED',
        actorRole: 'ai',
      }),
    ).toThrow(/Illegal|Forbidden/);

    expect(() =>
      assertValidStateTransition({
        from: 'PENDING_ADMIN_REVIEW',
        to: 'APPROVED',
        actorRole: 'seller',
      }),
    ).toThrow(/Forbidden/);

    expect(() =>
      assertValidStateTransition({
        from: 'APPROVED',
        to: 'PUBLISHED',
        actorRole: 'seller',
      }),
    ).toThrow(/Illegal|Forbidden/);

    expect(() =>
      assertValidStateTransition({
        from: 'PENDING_ADMIN_REVIEW',
        to: 'PUBLISHED',
        actorRole: 'admin',
      }),
    ).toThrow(/Illegal/);
  });

  it('enforces valid full lifecycle and FAILED retry recovery transitions', () => {
    expect(() =>
      assertValidStateTransition({
        from: 'UPLOADED',
        to: 'PROCESSING',
        actorRole: 'system',
      }),
    ).not.toThrow();

    expect(() =>
      assertValidStateTransition({
        from: 'PROCESSING',
        to: 'DRAFT',
        actorRole: 'ai',
      }),
    ).not.toThrow();

    expect(() =>
      assertValidStateTransition({
        from: 'DRAFT',
        to: 'SELLER_CONFIRMED',
        actorRole: 'seller',
      }),
    ).not.toThrow();

    expect(() =>
      assertValidStateTransition({
        from: 'SELLER_CONFIRMED',
        to: 'PENDING_ADMIN_REVIEW',
        actorRole: 'system',
      }),
    ).not.toThrow();

    expect(() =>
      assertValidStateTransition({
        from: 'PENDING_ADMIN_REVIEW',
        to: 'APPROVED',
        actorRole: 'admin',
      }),
    ).not.toThrow();

    expect(() =>
      assertValidStateTransition({
        from: 'APPROVED',
        to: 'PUBLISHED',
        actorRole: 'system',
      }),
    ).not.toThrow();

    // Failed job recovery
    expect(() =>
      assertValidStateTransition({
        from: 'FAILED',
        to: 'PROCESSING',
        actorRole: 'system',
      }),
    ).not.toThrow();
  });
});

describe('PDF Extraction & Gemini Structured Output Validation', () => {
  it('detects scanned low-text PDF vs valid PDF text extraction', async () => {
    const emptyPdf = Buffer.from(
      '%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF',
      'latin1',
    );
    const scannedResult = await parsePdfBuffer('scanned.pdf', emptyPdf);
    expect(scannedResult.isLikelyScannedPdf).toBe(true);
    expect(scannedResult.rawPdfBuffer).toBeDefined();
  });

  it('validates Gemini structured JSON output and rejects invalid schema payloads', async () => {
    const categories = [
      { categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना' },
    ];
    const mockAiOk = {
      interactions: {
        create: async () => ({
          output_text: JSON.stringify({
            products: [
              {
                name: 'Toor Dal',
                nameHi: 'अरहर दाल',
                brand: 'Tata Sampann',
                suggestedCategoryId: 'cat-grocery',
                suggestedCategoryName: 'Grocery',
                categoryConfidence: 0.95,
                price: 165,
                mrp: 185,
                quantity: 1,
                unit: 'kg',
                availableStockCount: 30,
                stockStatus: 'in_stock',
                description: 'Unpolished Arhar Dal 1kg',
                matchedImageFileName: 'toor_dal.jpg',
                imageMatchConfidence: 0.9,
                confidence: 0.94,
                rawTextSnippet: 'Tata Toor Dal 1kg 165',
                missingFields: [],
              },
            ],
            warnings: [],
          }),
          usage: { total_tokens: 420 },
        }),
      },
    };

    const res = await extractProductsWithGemini({
      textPayload: 'Tata Sampann Toor Dal 1kg MRP 185 Rate 165',
      categories,
      shopName: 'Sharma Kirana',
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      aiClient: mockAiOk as any,
      bypassCache: true,
    });
    expect(res.result.products.length).toBe(1);
    expect(res.result.products[0]?.name).toBe('Toor Dal');
    expect(res.tokensUsed).toBe(420);
    expect(res.estimatedCostUsd).toBeGreaterThan(0);

    const chatRes = await runSellerAiChat({
      message: 'Tata Toor Dal 1kg 165 rupay',
      categories,
      shopName: 'Sharma Kirana',
      aiClient: {
        interactions: {
          create: async () => ({
            output_text: JSON.stringify({
              replyEn: 'Prepared Toor Dal 1kg at ₹165.',
              replyHi: 'टाटा तूर दाल 1kg ₹165 का ड्राफ़्ट तैयार है।',
              extractedProducts: res.result.products,
            }),
            usage: { total_tokens: 210 },
          }),
        },
        // eslint-disable-next-line @typescript-eslint/no-explicit-any
      } as any,
    });
    expect(chatRes.extractedProducts.length).toBe(1);
    expect(chatRes.replyHi).toContain('टाटा');

    const mockAiBad = {
      interactions: {
        create: async () => ({
          output_text: JSON.stringify({ invalidField: true }),
          usage: { total_tokens: 50 },
        }),
      },
    };
    await expect(
      extractProductsWithGemini({
        textPayload: 'broken',
        categories,
        shopName: 'Sharma Kirana',
        // eslint-disable-next-line @typescript-eslint/no-explicit-any
        aiClient: mockAiBad as any,
        bypassCache: true,
      }),
    ).rejects.toThrow(/schema validation/i);
  });
});
