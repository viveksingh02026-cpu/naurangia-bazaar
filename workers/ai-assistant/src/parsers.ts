import { SUPPORTED_UNITS } from './types.ts';
import type {
  CategoryRef,
  ExtractedProductCandidate,
  SupportedUnit,
  StockStatus,
} from './types.ts';

const MAX_SPREADSHEET_ROWS = 400;
const MAX_ZIP_ENTRIES = 80;
const MAX_ZIP_UNCOMPRESSED_BYTES = 12 * 1024 * 1024;

export function stripDataUriPrefix(raw: string): string {
  const trimmed = raw.trim();
  const marker = ';base64,';
  const idx = trimmed.indexOf(marker);
  if (trimmed.startsWith('data:') && idx !== -1) {
    return trimmed.slice(idx + marker.length).trim();
  }
  return trimmed;
}

export function decodeBase64ToBytes(rawBase64: string): Uint8Array {
  const clean = stripDataUriPrefix(rawBase64).replace(/\s+/g, '');
  if (!clean) return new Uint8Array(0);
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

export function bytesToBase64(bytes: Uint8Array): string {
  let binary = '';
  const chunkSize = 0x8000;
  for (let i = 0; i < bytes.length; i += chunkSize) {
    const slice = bytes.subarray(i, Math.min(i + chunkSize, bytes.length));
    binary += String.fromCharCode(...slice);
  }
  return btoa(binary);
}

export function detectMimeType(
  fileName: string,
  bytes: Uint8Array,
  claimedMimeType?: string,
): { mime: string; ext: string; kind: 'image' | 'pdf' | 'xlsx' | 'zip' | 'text' | 'unknown' } {
  const ext = (fileName.split('.').pop() ?? '').toLowerCase();

  // Magic-byte signatures first
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { mime: 'image/jpeg', ext: ext === 'jpeg' ? 'jpeg' : 'jpg', kind: 'image' };
  }
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47
  ) {
    return { mime: 'image/png', ext: 'png', kind: 'image' };
  }
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return { mime: 'image/webp', ext: 'webp', kind: 'image' };
  }
  if (
    bytes.length >= 5 &&
    bytes[0] === 0x25 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x44 &&
    bytes[3] === 0x46 &&
    bytes[4] === 0x2d
  ) {
    return { mime: 'application/pdf', ext: 'pdf', kind: 'pdf' };
  }
  if (
    bytes.length >= 4 &&
    bytes[0] === 0x50 &&
    bytes[1] === 0x4b &&
    (bytes[2] === 0x03 || bytes[2] === 0x05 || bytes[2] === 0x07)
  ) {
    if (ext === 'xlsx' || claimedMimeType?.includes('spreadsheetml')) {
      return {
        mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ext: 'xlsx',
        kind: 'xlsx',
      };
    }
    return { mime: 'application/zip', ext: 'zip', kind: 'zip' };
  }

  if (ext === 'csv' || claimedMimeType === 'text/csv') {
    return { mime: 'text/csv', ext: 'csv', kind: 'text' };
  }
  if (ext === 'txt' || claimedMimeType === 'text/plain') {
    return { mime: 'text/plain', ext: 'txt', kind: 'text' };
  }

  return { mime: claimedMimeType || 'application/octet-stream', ext, kind: 'unknown' };
}

export function normalizeUnit(raw: unknown): SupportedUnit {
  const lower = String(raw ?? '').trim().toLowerCase();
  if ((SUPPORTED_UNITS as readonly string[]).includes(lower)) {
    return lower as SupportedUnit;
  }
  switch (lower) {
    case 'kilogram':
    case 'kilograms':
    case 'kgs':
    case 'kilo':
      return 'kg';
    case 'gm':
    case 'gms':
    case 'gram':
    case 'grams':
      return 'g';
    case 'l':
    case 'ltr':
    case 'liter':
    case 'litres':
    case 'liters':
      return 'litre';
    case 'milliliter':
    case 'millilitre':
      return 'ml';
    case 'pc':
    case 'piece':
    case 'pieces':
    case 'unit':
    case 'nos':
      return 'pcs';
    case 'pkt':
    case 'packet':
    case 'pouch':
      return 'pack';
    case 'doz':
      return 'dozen';
    case 'carton':
      return 'box';
    case 'btl':
      return 'bottle';
    case 'sack':
    case 'bori':
      return 'bag';
    default:
      return 'pcs';
  }
}

function normalizeStockStatus(raw: unknown, stockCount: number): StockStatus {
  const lower = String(raw ?? '').trim().toLowerCase();
  if (lower === 'in_stock' || lower === 'low_stock' || lower === 'out_of_stock') {
    return lower;
  }
  if (stockCount <= 0) return 'out_of_stock';
  if (stockCount <= 5) return 'low_stock';
  return 'in_stock';
}

export function parseCsvText(rawText: string): string {
  const cleaned = rawText.replace(/^\uFEFF/, '').trim();
  if (!cleaned) return '';
  const lines = cleaned.split(/\r?\n/).filter((l) => l.trim().length > 0);
  if (lines.length === 0) return '';
  return lines.slice(0, MAX_SPREADSHEET_ROWS + 1).join('\n');
}

function readUint16LE(bytes: Uint8Array, offset: number): number {
  return bytes[offset]! | (bytes[offset + 1]! << 8);
}

function readUint32LE(bytes: Uint8Array, offset: number): number {
  return (
    (bytes[offset]! |
      (bytes[offset + 1]! << 8) |
      (bytes[offset + 2]! << 16) |
      (bytes[offset + 3]! << 24)) >>>
    0
  );
}

async function inflateRawBytes(compressed: Uint8Array): Promise<Uint8Array> {
  const ds = new DecompressionStream('deflate-raw');
  const writer = ds.writable.getWriter();
  await writer.write(new Uint8Array(compressed));
  await writer.close();
  const ab = await new Response(ds.readable).arrayBuffer();
  return new Uint8Array(ab);
}

export async function extractZipEntries(
  zipBytes: Uint8Array,
): Promise<Array<{ name: string; bytes: Uint8Array }>> {
  // Locate End of Central Directory (0x06054b50) scanning backwards from the end.
  let eocdOffset = -1;
  const minSearch = Math.max(0, zipBytes.length - 65557);
  for (let i = zipBytes.length - 22; i >= minSearch; i--) {
    if (
      zipBytes[i] === 0x50 &&
      zipBytes[i + 1] === 0x4b &&
      zipBytes[i + 2] === 0x05 &&
      zipBytes[i + 3] === 0x06
    ) {
      eocdOffset = i;
      break;
    }
  }
  if (eocdOffset === -1) {
    throw new Error('Invalid ZIP/XLSX archive: EOCD signature not found.');
  }

  const totalEntries = readUint16LE(zipBytes, eocdOffset + 10);
  const centralDirOffset = readUint32LE(zipBytes, eocdOffset + 16);
  if (totalEntries > MAX_ZIP_ENTRIES) {
    throw new Error(`Archive contains too many entries (${totalEntries} > ${MAX_ZIP_ENTRIES}).`);
  }

  const out: Array<{ name: string; bytes: Uint8Array }> = [];
  let cursor = centralDirOffset;
  let totalUncompressed = 0;
  const decoder = new TextDecoder();

  for (let idx = 0; idx < totalEntries; idx++) {
    if (
      cursor + 46 > zipBytes.length ||
      zipBytes[cursor] !== 0x50 ||
      zipBytes[cursor + 1] !== 0x4b ||
      zipBytes[cursor + 2] !== 0x01 ||
      zipBytes[cursor + 3] !== 0x02
    ) {
      break;
    }
    const method = readUint16LE(zipBytes, cursor + 10);
    const compressedSize = readUint32LE(zipBytes, cursor + 20);
    const uncompressedSize = readUint32LE(zipBytes, cursor + 24);
    const fileNameLen = readUint16LE(zipBytes, cursor + 28);
    const extraLen = readUint16LE(zipBytes, cursor + 30);
    const commentLen = readUint16LE(zipBytes, cursor + 32);
    const localHeaderOffset = readUint32LE(zipBytes, cursor + 42);

    const name = decoder.decode(zipBytes.subarray(cursor + 46, cursor + 46 + fileNameLen));
    cursor += 46 + fileNameLen + extraLen + commentLen;

    if (name.endsWith('/') || name.includes('..') || name.startsWith('/')) {
      continue;
    }

    totalUncompressed += uncompressedSize;
    if (totalUncompressed > MAX_ZIP_UNCOMPRESSED_BYTES) {
      throw new Error('Archive exceeds uncompressed size limit.');
    }

    if (
      localHeaderOffset + 30 > zipBytes.length ||
      zipBytes[localHeaderOffset] !== 0x50 ||
      zipBytes[localHeaderOffset + 1] !== 0x4b
    ) {
      continue;
    }
    const localNameLen = readUint16LE(zipBytes, localHeaderOffset + 26);
    const localExtraLen = readUint16LE(zipBytes, localHeaderOffset + 28);
    const dataStart = localHeaderOffset + 30 + localNameLen + localExtraLen;
    const compressedSlice = zipBytes.subarray(dataStart, dataStart + compressedSize);

    let data: Uint8Array;
    if (method === 0) {
      data = compressedSlice;
    } else if (method === 8) {
      data = await inflateRawBytes(compressedSlice);
    } else {
      continue;
    }
    out.push({ name, bytes: data });
  }

  return out;
}

function decodeXmlEntities(raw: string): string {
  return raw
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&#(\d+);/g, (_, num) => String.fromCharCode(Number(num)))
    .trim();
}

export async function parseXlsxBytes(xlsxBytes: Uint8Array): Promise<string> {
  const entries = await extractZipEntries(xlsxBytes);
  const decoder = new TextDecoder();
  const sharedStringsEntry = entries.find((e) => e.name === 'xl/sharedStrings.xml');
  const sharedStrings: string[] = [];

  if (sharedStringsEntry) {
    const xml = decoder.decode(sharedStringsEntry.bytes);
    const siMatches = xml.matchAll(/<si[\s>][\s\S]*?<\/si>/g);
    for (const m of siMatches) {
      const parts = Array.from(m[0].matchAll(/<t(?:\s+[^>]*)?>([\s\S]*?)<\/t>/g)).map((t) =>
        decodeXmlEntities(t[1] ?? ''),
      );
      sharedStrings.push(parts.join(''));
    }
  }

  const sheetEntries = entries
    .filter((e) => /^xl\/worksheets\/sheet\d+\.xml$/i.test(e.name))
    .sort((a, b) => a.name.localeCompare(b.name));

  const lines: string[] = [];
  for (const sheet of sheetEntries) {
    const xml = decoder.decode(sheet.bytes);
    const rowMatches = xml.matchAll(/<row\b[^>]*>([\s\S]*?)<\/row>/g);
    for (const rowMatch of rowMatches) {
      if (lines.length >= MAX_SPREADSHEET_ROWS) break;
      const cellMatches = rowMatch[1]?.matchAll(/<c\b([^>]*)>([\s\S]*?)<\/c>/g) ?? [];
      const rowValues: string[] = [];
      for (const cell of cellMatches) {
        const attrs = cell[1] ?? '';
        const inner = cell[2] ?? '';
        const typeMatch = attrs.match(/\bt="([^"]+)"/);
        const cellType = typeMatch?.[1] ?? '';
        let val = '';
        if (cellType === 'inlineStr') {
          const tMatch = inner.match(/<t(?:\s+[^>]*)?>([\s\S]*?)<\/t>/);
          val = decodeXmlEntities(tMatch?.[1] ?? '');
        } else {
          const vMatch = inner.match(/<v>([\s\S]*?)<\/v>/);
          const rawVal = (vMatch?.[1] ?? '').trim();
          if (cellType === 's') {
            val = sharedStrings[Number.parseInt(rawVal, 10)] ?? '';
          } else {
            val = decodeXmlEntities(rawVal);
          }
        }
        if (val) rowValues.push(val);
      }
      if (rowValues.length > 0) {
        lines.push(rowValues.join(' | '));
      }
    }
  }

  return lines.join('\n');
}

export function fallbackMatchCategory(
  productText: string,
  categories: CategoryRef[],
): { categoryId: string; categoryName: string; confidence: number } {
  if (categories.length === 0) {
    return { categoryId: 'cat-grocery', categoryName: 'Grocery', confidence: 0.35 };
  }
  const haystack = productText.toLowerCase();
  const keywordMap: Array<[string[], string[]]> = [
    [['milk', 'doodh', 'paneer', 'curd', 'dahi', 'butter', 'cheese', 'ghee', 'amul'], ['dairy', 'milk', 'grocery']],
    [['atta', 'rice', 'chawal', 'dal', 'sugar', 'cheeni', 'oil', 'tel', 'salt', 'namak', 'masala', 'tea', 'chai', 'biscuit', 'maggi'], ['grocery', 'kirana', 'staples', 'food']],
    [['apple', 'banana', 'mango', 'potato', 'aloo', 'onion', 'pyaz', 'tomato', 'tamatar', 'vegetable', 'sabzi', 'fruit'], ['vegetable', 'fruit', 'produce', 'fresh']],
    [['soap', 'shampoo', 'cream', 'toothpaste', 'surf', 'detergent', 'cleaner', 'vim', 'harpic'], ['personal', 'care', 'household', 'cleaning', 'hygiene']],
    [['shirt', 't-shirt', 'jeans', 'kurta', 'saree', 'shoes', 'cloth', 'apparel'], ['fashion', 'clothing', 'wear', 'apparel']],
    [['charger', 'cable', 'earphone', 'bulb', 'led', 'switch', 'mobile', 'fan'], ['mobile', 'electronic', 'electrical', 'hardware', 'tools']],
  ];

  for (const cat of categories) {
    const label = `${cat.nameEn} ${cat.nameHi} ${cat.categoryId}`.toLowerCase();
    for (const word of label.split(/[^a-z0-9]+/)) {
      if (word.length >= 3 && haystack.includes(word)) {
        return { categoryId: cat.categoryId, categoryName: cat.nameEn, confidence: 0.85 };
      }
    }
  }

  for (const [productTerms, categoryTerms] of keywordMap) {
    if (productTerms.some((t) => haystack.includes(t))) {
      for (const cat of categories) {
        const label = `${cat.nameEn} ${cat.categoryId}`.toLowerCase();
        if (categoryTerms.some((ct) => label.includes(ct))) {
          return { categoryId: cat.categoryId, categoryName: cat.nameEn, confidence: 0.78 };
        }
      }
    }
  }

  const first = categories[0]!;
  return { categoryId: first.categoryId, categoryName: first.nameEn, confidence: 0.4 };
}

export function sanitizeExtractedProduct(
  raw: Record<string, unknown>,
  categories: CategoryRef[],
): ExtractedProductCandidate | null {
  const name = String(raw.name ?? '').trim().slice(0, 140);
  if (!name) return null;

  const missing = new Set<string>(
    Array.isArray(raw.missingFields)
      ? raw.missingFields
          .map((x) => String(x).trim())
          .filter((f) =>
            ['name', 'price', 'brand', 'category', 'quantity', 'unit', 'image', 'description'].includes(
              f,
            ),
          )
      : [],
  );

  const rawPrice = Number(raw.price ?? 0);
  const price = Number.isFinite(rawPrice) && rawPrice >= 0 ? rawPrice : 0;
  if (price <= 0) missing.add('price');

  const rawMrp = raw.mrp !== null && raw.mrp !== undefined ? Number(raw.mrp) : null;
  let mrp: number | null =
    rawMrp !== null && Number.isFinite(rawMrp) && rawMrp >= price ? rawMrp : null;
  if (mrp !== null && price === 0) mrp = null;

  const rawBrand = String(raw.brand ?? '').trim();
  const brand = (rawBrand || 'Local').slice(0, 80);
  if (!rawBrand || rawBrand.toLowerCase() === 'unknown') missing.add('brand');

  const rawQty = Number(raw.quantity ?? 1);
  const quantity = Number.isFinite(rawQty) && rawQty > 0 ? rawQty : 1;
  const unit = normalizeUnit(raw.unit);

  const rawStockCount = Number(raw.availableStockCount ?? 10);
  const availableStockCount =
    Number.isFinite(rawStockCount) && rawStockCount >= 0 ? Math.round(rawStockCount) : 10;
  const stockStatus = normalizeStockStatus(raw.stockStatus, availableStockCount);

  const rawCatId = String(raw.suggestedCategoryId ?? raw.categoryId ?? '').trim();
  const rawCatName = String(raw.suggestedCategoryName ?? '').trim();
  let categoryConfidence = Number(raw.categoryConfidence ?? 0.65);
  if (!Number.isFinite(categoryConfidence)) categoryConfidence = 0.65;

  let categoryId = rawCatId;
  let categoryName = rawCatName;
  const matchedCat = categories.find(
    (c) =>
      c.categoryId === categoryId ||
      (categoryName && c.nameEn.toLowerCase() === categoryName.toLowerCase()),
  );
  if (matchedCat) {
    categoryId = matchedCat.categoryId;
    categoryName = matchedCat.nameEn;
  } else {
    const fb = fallbackMatchCategory(`${name} ${brand} ${rawCatName}`, categories);
    categoryId = fb.categoryId;
    categoryName = fb.categoryName;
    categoryConfidence = Math.min(categoryConfidence, fb.confidence);
  }
  if (!categoryId) missing.add('category');

  const description = String(raw.description ?? '').trim().slice(0, 500);
  if (!description) missing.add('description');

  const matchedImageFileName = String(raw.matchedImageFileName ?? '').trim();
  if (!matchedImageFileName) missing.add('image');

  const confidenceRaw = Number(raw.confidence ?? 0.8);
  const confidence = Number.isFinite(confidenceRaw)
    ? Math.max(0, Math.min(1, confidenceRaw))
    : 0.8;

  return {
    name,
    nameHi: String(raw.nameHi ?? '').trim().slice(0, 140),
    brand,
    suggestedCategoryId: categoryId,
    suggestedCategoryName: categoryName,
    categoryConfidence: Math.max(0, Math.min(1, categoryConfidence)),
    price,
    mrp,
    quantity,
    unit,
    availableStockCount,
    stockStatus,
    description,
    matchedImageFileName,
    imageMatchConfidence: matchedImageFileName ? 0.85 : 0,
    confidence,
    rawTextSnippet: String(raw.rawTextSnippet ?? '').trim().slice(0, 240),
    missingFields: Array.from(missing),
  };
}
