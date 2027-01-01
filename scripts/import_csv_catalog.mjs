#!/usr/bin/env node
/**
 * Idempotent CSV -> Firestore Bulk Catalog Importer for Naurangia Bazaar (Spark Mode).
 *
 * Imports products from `scripts/data/purvanchal_kirana_catalogue.csv` into the target
 * shop (default: Home Delivery `WK8PvZlS18LLiIRAGVgE`) and uploads compressed
 * subcategory AI images (`full <= 100 KB`, `thumb <= 10 KB` JPEG) into `media/{mediaId}`
 * so `publish_cdn.mjs` serves them from Cloudflare Pages at 0 Firestore reads.
 *
 * Usage:
 *   node scripts/import_csv_catalog.mjs                        # Dry-run validation & stats
 *   node scripts/import_csv_catalog.mjs --apply                # Write media + products to Firestore
 *   node scripts/import_csv_catalog.mjs --apply --media-only   # Write only media/subcat_* docs
 *   GEMINI_API_KEY=... node scripts/import_csv_catalog.mjs --generate-ai-images --media-only --apply
 */

import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);

export const DEFAULT_SHOP_ID = 'WK8PvZlS18LLiIRAGVgE';
export const DEFAULT_AREA_ID = 'naurangia';
export const DEFAULT_CDN_BASE_URL = 'https://naurangia-bazaar.pages.dev';
export const DEFAULT_DATABASE_ID = '(default)';
export const DEFAULT_GEMINI_IMAGE_MODELS = [
  'gemini-3.1-flash-lite-image',
  'gemini-3.1-flash-image',
  'gemini-3-pro-image',
];

const MAX_FULL_BYTES = 95 * 1024;
const MAX_THUMB_BYTES = 9.5 * 1024;
const SUPPORTED_UNITS = new Set([
  'kg',
  'g',
  'litre',
  'ml',
  'pcs',
  'pack',
  'dozen',
  'box',
  'bottle',
  'bag',
]);

export function parseCsvLine(line) {
  const out = [];
  let cur = '';
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"') {
      if (inQuotes && line[i + 1] === '"') {
        cur += '"';
        i++;
      } else {
        inQuotes = !inQuotes;
      }
      continue;
    }
    if (ch === ',' && !inQuotes) {
      out.push(cur.trim());
      cur = '';
      continue;
    }
    cur += ch;
  }
  out.push(cur.trim());
  return out;
}

export function parseCsvCatalog(csvText) {
  const lines = csvText
    .replace(/^\uFEFF/, '')
    .split(/\r?\n/)
    .filter((l) => l.trim().length > 0);
  if (lines.length < 2) return [];
  const header = parseCsvLine(lines[0]).map((h) => h.trim());
  const rows = [];
  for (let i = 1; i < lines.length; i++) {
    const cols = parseCsvLine(lines[i]);
    if (cols.length < 9) continue;
    const row = {};
    for (let c = 0; c < header.length; c++) {
      row[header[c]] = (cols[c] ?? '').trim();
    }
    rows.push(row);
  }
  return rows;
}

export function slugifySubcategory(subcat) {
  return String(subcat || '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 64);
}

export function normalizeUnit(rawUnit) {
  const u = String(rawUnit || '').trim().toLowerCase();
  if (SUPPORTED_UNITS.has(u)) return u;
  switch (u) {
    case 'gram':
    case 'grams':
    case 'gm':
    case 'gms':
      return 'g';
    case 'kilogram':
    case 'kilograms':
    case 'kgs':
      return 'kg';
    case 'l':
    case 'ltr':
    case 'ltrs':
    case 'liter':
    case 'liters':
    case 'litres':
      return 'litre';
    case 'piece':
    case 'pieces':
    case 'pc':
      return 'pcs';
    case 'packet':
    case 'packets':
    case 'pkt':
    case 'pouch':
      return 'pack';
    case 'doz':
    case 'dz':
      return 'dozen';
    default:
      return 'pcs';
  }
}

export function parsePackageQuantity(packageSize, unit) {
  const match = String(packageSize || '').match(/(\d+(?:\.\d+)?)/);
  if (match) {
    const n = Number(match[1]);
    if (Number.isFinite(n) && n > 0 && n <= 100000) return n;
  }
  return unit === 'kg' || unit === 'litre' ? 1 : 1;
}

export function parsePriceRangeMax(priceRange, sellingPrice) {
  const matches = Array.from(String(priceRange || '').matchAll(/(\d+(?:\.\d+)?)/g))
    .map((m) => Number(m[1]))
    .filter((n) => Number.isFinite(n) && n > 0);
  if (matches.length === 0) return null;
  const maxVal = Math.max(...matches);
  return maxVal > sellingPrice ? maxVal : null;
}

export function mapCsvCategoryToAppCategoryId(csvCategory, csvSubcategory) {
  const cat = String(csvCategory || '').trim().toLowerCase();
  const sub = String(csvSubcategory || '').trim().toLowerCase();
  if (cat === 'milk & dairy products') {
    return 'xEsBKwEdUHc5X4157dbW'; // Sabzi, Fal & Dairy
  }
  if (
    cat === 'kitchen utilities' ||
    cat === 'plastic & household items' ||
    cat === 'household cleaning products' ||
    cat === 'dishwashing products' ||
    cat === 'laundry products' ||
    cat === 'mosquito & insect protection'
  ) {
    return 'cat-home'; // Home & Kitchen
  }
  if (
    cat === 'tailoring & small repair items' ||
    cat === 'rural farm & cattle essentials' ||
    sub === 'batteries & lighting'
  ) {
    return 'cat-hardware'; // Tools & Hardware
  }
  return 'cat-grocery'; // Kirana & Grocery
}

export function buildComparisonKey(brand, name, quantity, unit) {
  const clean = (s) =>
    String(s || '')
      .trim()
      .toLowerCase()
      .replace(/[^a-z0-9\s]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  const qtyText = Number.isInteger(quantity)
    ? String(quantity)
    : quantity.toFixed(2).replace(/\.?0+$/, '');
  return `${clean(brand)}|${clean(name)}|${qtyText}|${unit}`.slice(0, 240);
}

export function buildProductId(shopId, row) {
  const key = [
    shopId,
    row['Category'],
    row['Subcategory'],
    row['Product Name'],
    row['Variant'],
    row['Package Size'],
    row['Unit'],
  ].join('|');
  const hash = crypto.createHash('sha1').update(key).digest('hex').slice(0, 18);
  return `hd_${hash}`;
}

export function buildProductPayload(row, options = {}) {
  const shopId = options.shopId || DEFAULT_SHOP_ID;
  const areaId = options.areaId || DEFAULT_AREA_ID;
  const cdnBaseUrl = (options.cdnBaseUrl || DEFAULT_CDN_BASE_URL).replace(/\/+$/, '');
  const nowValue = options.nowValue ?? new Date();

  const category = String(row['Category'] || '').trim();
  const subcategory = String(row['Subcategory'] || '').trim();
  const productName = String(row['Product Name'] || '').trim();
  const hindiName = String(row['Hindi Name'] || '').trim();
  const variant = String(row['Variant'] || '').trim();
  const packageSize = String(row['Package Size'] || '').trim();
  const demand = String(row['Demand'] || '').trim();

  const unit = normalizeUnit(row['Unit']);
  const quantity = parsePackageQuantity(packageSize, unit);
  const price = Number(row['Est. Retail Price (INR)'] || 0);
  if (!productName || !Number.isFinite(price) || price <= 0) {
    throw new Error(`Invalid row "${productName}" price=${row['Est. Retail Price (INR)']}`);
  }

  const mrp = parsePriceRangeMax(row['Price Range (INR)'], price);
  const discountPercent =
    mrp && mrp > price
      ? Math.min(95, Math.max(1, Math.round(((mrp - price) / mrp) * 100)))
      : 0;

  const fullNameRaw =
    variant && !productName.toLowerCase().includes(variant.toLowerCase())
      ? `${productName} - ${variant}`
      : productName;
  const name = fullNameRaw.slice(0, 140);

  const nameHiRaw = hindiName
    ? variant
      ? `${hindiName} (${variant})`
      : hindiName
    : name;
  const nameHi = nameHiRaw.slice(0, 140);

  const brand = 'Local';
  const categoryId = mapCsvCategoryToAppCategoryId(category, subcategory);
  const subSlug = slugifySubcategory(subcategory);
  const mediaId = `subcat_${subSlug}`;
  const thumbUrl = `${cdnBaseUrl}/images/thumb/${mediaId}.jpg`;
  const fullUrl = `${cdnBaseUrl}/images/full/${mediaId}.jpg`;

  const productId = buildProductId(shopId, row);
  const descParts = [category, subcategory, demand].filter(Boolean);
  const description = descParts.join(' • ').slice(0, 500);

  const docData = {
    productId,
    shopId,
    areaId,
    name,
    nameHi,
    brand,
    categoryId,
    price,
    ...(mrp ? { mrp, discountPercent } : {}),
    quantity,
    unit,
    availableStockCount: 25,
    stockStatus: 'in_stock',
    imageUrl: thumbUrl,
    imageUrls: [fullUrl],
    description,
    comparisonKey: buildComparisonKey(brand, name, quantity, unit),
    isActive: true,
    isModeratedBlocked: false,
    shopPublic: true,
    approvalStatus: 'approved',
    isFeatured: false,
    orderCount: 0,
    createdAt: nowValue,
    updatedAt: nowValue,
  };

  return { productId, mediaId, subSlug, subcategory, category, docData };
}

async function compressImagePair(sharpFn, inputPath) {
  const srcBuf = fs.readFileSync(inputPath);

  const encodeUnderLimit = async (maxDim, maxBytes, qualities) => {
    let dim = maxDim;
    for (let step = 0; step < 5; step++) {
      for (const quality of qualities) {
        const out = await sharpFn(srcBuf)
          .rotate()
          .resize({ width: dim, height: dim, fit: 'inside', withoutEnlargement: true })
          .jpeg({ quality, mozjpeg: true })
          .toBuffer();
        if (out.length <= maxBytes) return out;
      }
      dim = Math.max(64, Math.round(dim * 0.78));
    }
    throw new Error(`Unable to compress ${inputPath} under ${maxBytes} bytes`);
  };

  const fullBuf = await encodeUnderLimit(512, MAX_FULL_BYTES, [82, 72, 60, 48]);
  const thumbBuf = await encodeUnderLimit(200, MAX_THUMB_BYTES, [72, 58, 45, 35]);

  return {
    fullBuf,
    thumbBuf,
    fullDataUri: `data:image/jpeg;base64,${fullBuf.toString('base64')}`,
    thumbDataUri: `data:image/jpeg;base64,${thumbBuf.toString('base64')}`,
  };
}

function escapeXml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function paletteForCategory(category) {
  const c = String(category || '').toLowerCase();
  if (c.includes('dairy') || c.includes('milk')) return { bg: '#EFF6FF', accent: '#1D4ED8', pill: '#DBEAFE', tag: 'DAIRY & FRESH' };
  if (c.includes('oil') || c.includes('spice') || c.includes('masala')) return { bg: '#FFF7ED', accent: '#C2410C', pill: '#FFEDD5', tag: 'KITCHEN ESSENTIALS' };
  if (c.includes('clean') || c.includes('laundry') || c.includes('dish') || c.includes('mosquito')) return { bg: '#ECFEFF', accent: '#0E7490', pill: '#CFFAFE', tag: 'HOME CARE' };
  if (c.includes('bath') || c.includes('hair') || c.includes('oral') || c.includes('skin') || c.includes('women') || c.includes('men') || c.includes('baby')) return { bg: '#FDF2F8', accent: '#BE185D', pill: '#FCE7F3', tag: 'PERSONAL CARE' };
  if (c.includes('drink') || c.includes('tea') || c.includes('coffee') || c.includes('snack') || c.includes('biscuit') || c.includes('chocolate')) return { bg: '#FEFCE8', accent: '#A16207', pill: '#FEF08A', tag: 'SNACKS & DRINKS' };
  if (c.includes('puja') || c.includes('festival')) return { bg: '#FFF1F2', accent: '#B91C1C', pill: '#FFE4E6', tag: 'PUJA & FESTIVAL' };
  return { bg: '#F5F3FF', accent: '#5B21B6', pill: '#EDE9FE', tag: 'KIRANA BAZAAR' };
}

async function generateFallbackCardPair(sharpFn, meta) {
  const pal = paletteForCategory(meta.category);
  const titleWords = String(meta.subcategory || meta.sampleProduct || 'Kirana Item').split(/\s+/);
  const line1 = titleWords.slice(0, 3).join(' ');
  const line2 = titleWords.slice(3, 6).join(' ');
  const sample = String(meta.sampleProduct || '').slice(0, 28);
  const catLabel = String(meta.category || '').slice(0, 30);

  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
    <rect width="512" height="512" fill="#FFFFFF"/>
    <rect x="28" y="28" width="456" height="456" rx="36" fill="${pal.bg}" stroke="${pal.pill}" stroke-width="4"/>
    <rect x="136" y="64" width="240" height="36" rx="18" fill="${pal.pill}"/>
    <text x="256" y="88" font-family="DejaVu Sans, Arial, sans-serif" font-size="16" font-weight="700" fill="${pal.accent}" text-anchor="middle">${escapeXml(pal.tag)}</text>
    <circle cx="256" cy="204" r="68" fill="#FFFFFF" stroke="${pal.pill}" stroke-width="5"/>
    <rect x="220" y="178" width="72" height="58" rx="10" fill="${pal.accent}" opacity="0.9"/>
    <path d="M236 178 C236 156 276 156 276 178" fill="none" stroke="${pal.accent}" stroke-width="7" stroke-linecap="round"/>
    <text x="256" y="324" font-family="DejaVu Sans, Arial, sans-serif" font-size="30" font-weight="800" fill="#1E1B4B" text-anchor="middle">${escapeXml(line1)}</text>
    ${line2 ? `<text x="256" y="362" font-family="DejaVu Sans, Arial, sans-serif" font-size="26" font-weight="700" fill="#312E81" text-anchor="middle">${escapeXml(line2)}</text>` : ''}
    <text x="256" y="406" font-family="DejaVu Sans, Arial, sans-serif" font-size="19" font-weight="600" fill="${pal.accent}" text-anchor="middle">${escapeXml(sample)}</text>
    <text x="256" y="444" font-family="DejaVu Sans, Arial, sans-serif" font-size="15" fill="#64748B" text-anchor="middle">${escapeXml(catLabel)}</text>
  </svg>`;

  const svgBuf = Buffer.from(svg, 'utf8');
  const fullBuf = await sharpFn(svgBuf).jpeg({ quality: 82, mozjpeg: true }).toBuffer();
  const thumbBuf = await sharpFn(svgBuf)
    .resize({ width: 200, height: 200, fit: 'inside' })
    .jpeg({ quality: 68, mozjpeg: true })
    .toBuffer();

  return {
    fullBuf,
    thumbBuf,
    fullDataUri: `data:image/jpeg;base64,${fullBuf.toString('base64')}`,
    thumbDataUri: `data:image/jpeg;base64,${thumbBuf.toString('base64')}`,
  };
}

function findImageFile(imagesDir, slug) {
  for (const ext of ['.jpg', '.jpeg', '.png', '.webp']) {
    const candidate = path.join(imagesDir, `${slug}${ext}`);
    if (fs.existsSync(candidate)) return candidate;
  }
  return null;
}

export function getConfiguredImageModels(envValue = process.env.GEMINI_IMAGE_MODELS) {
  const raw = String(envValue || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  return raw.length > 0 ? raw : [...DEFAULT_GEMINI_IMAGE_MODELS];
}

export function buildProductImagePrompt(meta) {
  const sample = meta?.sampleProduct ? `, such as "${meta.sampleProduct}"` : '';
  return (
    `High-resolution commercial e-commerce studio product photograph representing "${meta?.subcategory || meta?.slug || 'Kirana Product'}" ` +
    `(category: ${meta?.category || 'Kirana & Grocery'}) for an Indian kirana and grocery store${sample}. ` +
    `Single centered clean studio composition on a soft pure white or light neutral background, ` +
    `crisp softbox lighting, appetizing realistic retail packaging or fresh produce/staple, ` +
    `no watermarks, no price tags, no clutter, no collage, square 1:1 framing.`
  );
}

function parseRetryAfterMs(headers) {
  const raw = headers?.get?.('retry-after');
  if (!raw) return null;
  const seconds = Number(raw);
  if (Number.isFinite(seconds) && seconds >= 0) {
    return Math.min(30000, Math.round(seconds * 1000));
  }
  const targetMs = Date.parse(raw);
  if (Number.isFinite(targetMs)) {
    return Math.min(30000, Math.max(0, targetMs - Date.now()));
  }
  return null;
}

function extractInlineImageFromGeminiJson(json) {
  const candidates = Array.isArray(json?.candidates) ? json.candidates : [];
  for (const candidate of candidates) {
    const parts = Array.isArray(candidate?.content?.parts) ? candidate.content.parts : [];
    for (const part of parts) {
      const inline = part?.inlineData || part?.inline_data;
      if (inline?.data) {
        const mimeType = String(inline.mimeType || inline.mime_type || 'image/png').toLowerCase();
        const ext = mimeType.includes('jpeg') || mimeType.includes('jpg')
          ? '.jpg'
          : mimeType.includes('webp')
            ? '.webp'
            : '.png';
        return {
          buffer: Buffer.from(inline.data, 'base64'),
          mimeType,
          ext,
        };
      }
    }
  }
  return null;
}

function classifyGeminiHttpError(status, bodyText) {
  const lower = String(bodyText || '').toLowerCase();
  if (status === 401 || status === 403) {
    return { fatal: true, transient: false, unsupportedModel: false, hardQuota: false };
  }
  if (
    status === 404 ||
    (status === 400 &&
      (lower.includes('not found') ||
        lower.includes('not supported') ||
        lower.includes('unknown model') ||
        lower.includes('invalid model')))
  ) {
    return { fatal: false, transient: false, unsupportedModel: true, hardQuota: false };
  }
  const mentionsZeroQuota =
    lower.includes('limit: 0') ||
    lower.includes('per_day') ||
    lower.includes('perday') ||
    lower.includes('billing') ||
    lower.includes('free_tier_requests');
  if (status === 429 && mentionsZeroQuota) {
    return { fatal: false, transient: false, unsupportedModel: false, hardQuota: true };
  }
  if (status === 429 || status === 503 || status === 500 || status === 502 || status === 504) {
    return { fatal: false, transient: true, unsupportedModel: false, hardQuota: false };
  }
  return { fatal: false, transient: false, unsupportedModel: false, hardQuota: false };
}

export async function generateAiImageWithGeminiApi({
  apiKey,
  meta,
  models = getConfiguredImageModels(),
  fetchImpl = globalThis.fetch,
  sleepFn = (ms) => new Promise((r) => setTimeout(r, ms)),
  randomFn = Math.random,
  maxRetriesPerModel = 2,
}) {
  if (!apiKey) {
    const err = new Error('GEMINI_API_KEY is missing');
    err.fatal = true;
    throw err;
  }
  if (typeof fetchImpl !== 'function') {
    throw new Error('fetch implementation is unavailable');
  }
  if (!Array.isArray(models) || models.length === 0) {
    const err = new Error('No image generation models available');
    err.quotaExhausted = true;
    throw err;
  }

  const prompt = buildProductImagePrompt(meta);
  const unsupportedModels = [];
  const errors = [];
  let sawHardQuota = false;
  let sawSuccessAttempt = false;

  for (const model of models) {
    for (let attempt = 0; attempt <= maxRetriesPerModel; attempt++) {
      let res;
      let rawText = '';
      try {
        res = await fetchImpl(
          `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
          {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: JSON.stringify({
              contents: [{ role: 'user', parts: [{ text: prompt }] }],
              generationConfig: {
                responseModalities: ['TEXT', 'IMAGE'],
              },
            }),
          },
        );
        rawText = await res.text();
      } catch (networkErr) {
        errors.push({ model, attempt: attempt + 1, message: networkErr?.message || String(networkErr) });
        if (attempt < maxRetriesPerModel) {
          const backoffMs = Math.min(15000, 2000 * (2 ** attempt)) + Math.round(randomFn() * 750);
          await sleepFn(backoffMs);
          continue;
        }
        break;
      }

      let parsedJson = null;
      try {
        parsedJson = rawText ? JSON.parse(rawText) : null;
      } catch {
        parsedJson = null;
      }

      if (res.ok) {
        sawSuccessAttempt = true;
        const image = extractInlineImageFromGeminiJson(parsedJson);
        if (image && image.buffer.length > 0) {
          return {
            ...image,
            model,
            attempts: attempt + 1,
            unsupportedModels,
          };
        }
        const blockReason = parsedJson?.promptFeedback?.blockReason || parsedJson?.candidates?.[0]?.finishReason || 'no_image_part';
        errors.push({ model, status: res.status, message: `No image returned (${blockReason})` });
        break;
      }

      const apiMsg = parsedJson?.error?.message || rawText.slice(0, 300) || `HTTP ${res.status}`;
      const cls = classifyGeminiHttpError(res.status, apiMsg);
      errors.push({ model, status: res.status, message: apiMsg });

      if (cls.fatal) {
        const err = new Error(`Gemini API fatal HTTP ${res.status} on ${model}: ${apiMsg}`);
        err.fatal = true;
        err.status = res.status;
        err.unsupportedModels = unsupportedModels;
        throw err;
      }
      if (cls.unsupportedModel) {
        unsupportedModels.push(model);
        break;
      }
      if (cls.hardQuota) {
        sawHardQuota = true;
        break;
      }
      if (cls.transient && attempt < maxRetriesPerModel) {
        const retryAfterMs = parseRetryAfterMs(res.headers);
        const backoffMs =
          retryAfterMs ?? Math.min(15000, 2000 * (2 ** attempt)) + Math.round(randomFn() * 750);
        await sleepFn(backoffMs);
        continue;
      }
      break;
    }
  }

  const last = errors[errors.length - 1] || {};
  const err = new Error(
    `All image models failed for ${meta?.slug || meta?.subcategory || 'item'}: ${last.message || 'unknown error'}`,
  );
  err.status = last.status;
  err.unsupportedModels = unsupportedModels;
  err.quotaExhausted = sawHardQuota || (!sawSuccessAttempt && errors.some((e) => e.status === 429));
  err.details = errors;
  throw err;
}

export async function generateMissingAiImages({
  subcatMeta,
  imagesDir,
  apiKey,
  sharpFn = null,
  models = getConfiguredImageModels(),
  concurrency = Number(process.env.GEMINI_IMAGE_CONCURRENCY || 2),
  delayMs = Number(process.env.GEMINI_IMAGE_DELAY_MS || 300),
  limit = Number(process.env.GEMINI_IMAGE_LIMIT || 0),
  fetchImpl = globalThis.fetch,
  sleepFn = (ms) => new Promise((r) => setTimeout(r, ms)),
  generateFn = generateAiImageWithGeminiApi,
}) {
  fs.mkdirSync(imagesDir, { recursive: true });

  const missingSlugs = [];
  for (const slug of subcatMeta.keys()) {
    if (!findImageFile(imagesDir, slug)) {
      missingSlugs.push(slug);
    }
  }

  const targetSlugs = limit > 0 ? missingSlugs.slice(0, limit) : missingSlugs;
  const activeModels = [...models];
  const generatedSlugs = [];
  const failedSlugs = [];
  const modelUsage = {};
  let stoppedReason = null;
  let consecutiveQuotaFailures = 0;

  if (!apiKey || targetSlugs.length === 0) {
    return {
      attempted: 0,
      generatedSlugs,
      failedSlugs,
      modelUsage,
      activeModels,
      stoppedReason: !apiKey ? 'missing_gemini_api_key' : 'nothing_missing',
    };
  }

  const workerCount = Math.min(4, Math.max(1, Number.isFinite(concurrency) ? concurrency : 2));
  let cursor = 0;

  const runWorker = async () => {
    while (true) {
      if (stoppedReason || activeModels.length === 0) return;
      const idx = cursor++;
      if (idx >= targetSlugs.length) return;

      const slug = targetSlugs[idx];
      const meta = subcatMeta.get(slug);
      try {
        const res = await generateFn({
          apiKey,
          meta,
          models: [...activeModels],
          fetchImpl,
          sleepFn,
        });

        for (const badModel of res.unsupportedModels || []) {
          const pos = activeModels.indexOf(badModel);
          if (pos !== -1) activeModels.splice(pos, 1);
        }

        let outPath;
        if (sharpFn) {
          outPath = path.join(imagesDir, `${slug}.jpg`);
          const normalizedBuf = await sharpFn(res.buffer)
            .rotate()
            .resize({ width: 1024, height: 1024, fit: 'inside', withoutEnlargement: true })
            .jpeg({ quality: 90, mozjpeg: true })
            .toBuffer();
          fs.writeFileSync(outPath, normalizedBuf);
        } else {
          outPath = path.join(imagesDir, `${slug}${res.ext || '.jpg'}`);
          fs.writeFileSync(outPath, res.buffer);
        }

        consecutiveQuotaFailures = 0;
        generatedSlugs.push(slug);
        modelUsage[res.model] = (modelUsage[res.model] || 0) + 1;
        console.log(
          `[ai-image] ${idx + 1}/${targetSlugs.length} OK slug=${slug} model=${res.model} bytes=${res.buffer.length}`,
        );
      } catch (err) {
        for (const badModel of err?.unsupportedModels || []) {
          const pos = activeModels.indexOf(badModel);
          if (pos !== -1) activeModels.splice(pos, 1);
        }
        failedSlugs.push({ slug, error: err?.message || String(err) });
        console.warn(`[ai-image] ${idx + 1}/${targetSlugs.length} FAIL slug=${slug}: ${err?.message || err}`);

        if (err?.fatal) {
          stoppedReason = `fatal_api_error_${err.status || 'auth'}`;
          return;
        }
        if (activeModels.length === 0) {
          stoppedReason = 'no_supported_image_models';
          return;
        }
        if (err?.quotaExhausted) {
          consecutiveQuotaFailures++;
          if (consecutiveQuotaFailures >= 2) {
            stoppedReason = 'quota_exhausted';
            return;
          }
        }
      }

      if (delayMs > 0 && !stoppedReason) {
        await sleepFn(delayMs);
      }
    }
  };

  await Promise.all(Array.from({ length: workerCount }, () => runWorker()));

  return {
    attempted: generatedSlugs.length + failedSlugs.length,
    generatedSlugs,
    failedSlugs,
    modelUsage,
    activeModels,
    stoppedReason,
  };
}

async function runCli() {
  const apply = process.argv.includes('--apply');
  const mediaOnly =
    process.argv.includes('--media-only') || process.env.MEDIA_ONLY === 'true';
  const generateAiImages =
    process.argv.includes('--generate-ai-images') || process.env.GENERATE_AI_IMAGES === 'true';
  const forceMediaSync = process.env.FORCE_MEDIA_SYNC === 'true';
  const scriptDir = path.dirname(fileURLToPath(import.meta.url));
  const csvPath = path.resolve(
    process.env.CSV_PATH || path.join(scriptDir, 'data', 'purvanchal_kirana_catalogue.csv'),
  );
  const imagesDir = path.resolve(
    process.env.IMAGES_DIR || path.join(scriptDir, 'data', 'subcat_images'),
  );
  const shopId = process.env.TARGET_SHOP_ID || DEFAULT_SHOP_ID;
  const areaId = process.env.TARGET_AREA_ID || DEFAULT_AREA_ID;
  const cdnBaseUrl = process.env.CDN_BASE_URL || DEFAULT_CDN_BASE_URL;
  const databaseId = process.env.FIRESTORE_DATABASE_ID || DEFAULT_DATABASE_ID;
  const geminiApiKey = String(process.env.GEMINI_API_KEY || '').trim();

  const csvText = fs.readFileSync(csvPath, 'utf8');
  const rows = parseCsvCatalog(csvText);

  const products = [];
  const subcatMeta = new Map();
  const seenProductIds = new Set();
  const categoryCounts = new Map();

  for (const row of rows) {
    const built = buildProductPayload(row, { shopId, areaId, cdnBaseUrl });
    if (seenProductIds.has(built.productId)) continue;
    seenProductIds.add(built.productId);
    products.push(built);
    if (!subcatMeta.has(built.subSlug)) {
      subcatMeta.set(built.subSlug, {
        slug: built.subSlug,
        category: built.category,
        subcategory: built.subcategory,
        sampleProduct: String(row['Product Name'] || '').trim(),
      });
    }
    categoryCounts.set(
      built.docData.categoryId,
      (categoryCounts.get(built.docData.categoryId) || 0) + 1,
    );
  }

  const preExistingSlugs = new Set();
  const initialMissingSlugs = [];
  for (const slug of subcatMeta.keys()) {
    if (findImageFile(imagesDir, slug)) {
      preExistingSlugs.add(slug);
    } else {
      initialMissingSlugs.push(slug);
    }
  }

  let sharpFn = null;
  if (apply || generateAiImages) {
    const sharpMod = await import('sharp');
    sharpFn = sharpMod.default || sharpMod;
  }

  let aiGenReport = null;
  const newlyGeneratedSet = new Set();
  if (generateAiImages && initialMissingSlugs.length > 0) {
    if (!geminiApiKey) {
      console.warn('[ai-image] GENERATE_AI_IMAGES=true but GEMINI_API_KEY is empty; skipping Gemini API generation.');
    } else {
      aiGenReport = await generateMissingAiImages({
        subcatMeta,
        imagesDir,
        apiKey: geminiApiKey,
        sharpFn,
      });
      for (const s of aiGenReport.generatedSlugs) newlyGeneratedSet.add(s);
    }
  }

  let matchedImages = 0;
  const fallbackCards = [];
  for (const slug of subcatMeta.keys()) {
    if (findImageFile(imagesDir, slug)) {
      matchedImages++;
    } else {
      fallbackCards.push(slug);
    }
  }

  console.log(
    JSON.stringify(
      {
        mode: apply ? 'APPLY' : 'DRY_RUN',
        mediaOnly,
        generateAiImages,
        shopId,
        areaId,
        totalCsvRows: rows.length,
        uniqueProducts: products.length,
        uniqueSubcategories: subcatMeta.size,
        fromBundleCount: preExistingSlugs.size,
        aiGeneratedCount: newlyGeneratedSet.size,
        matchedAiImages: matchedImages,
        fallbackCardImages: fallbackCards.length,
        aiGenerationReport: aiGenReport
          ? {
              attempted: aiGenReport.attempted,
              modelUsage: aiGenReport.modelUsage,
              stoppedReason: aiGenReport.stoppedReason,
              failedCount: aiGenReport.failedSlugs.length,
              failedSlugs: aiGenReport.failedSlugs.slice(0, 15),
            }
          : null,
        categoryDistribution: Object.fromEntries(categoryCounts),
      },
      null,
      2,
    ),
  );

  if (!apply) return;

  const firebaseAppMod = require('firebase-admin/app');
  const firestoreMod = require('firebase-admin/firestore');

  if (!firebaseAppMod.getApps().length) {
    firebaseAppMod.initializeApp({
      credential: firebaseAppMod.applicationDefault(),
    });
  }
  const db = firestoreMod.getFirestore();
  db.settings({ databaseId });
  const serverTimestamp = firestoreMod.FieldValue.serverTimestamp();

  // 1. Determine which subcategory media docs to write to Firestore.
  //    In --media-only mode with AI generation, upload newly generated real AI images
  //    (or all on-disk AI images if generation was disabled or FORCE_MEDIA_SYNC=true)
  //    and avoid overwriting fallback slots until real AI images are generated.
  const allSlugs = Array.from(subcatMeta.keys());
  const slugList = mediaOnly
    ? allSlugs.filter((slug) => {
        const hasImg = Boolean(findImageFile(imagesDir, slug));
        if (!hasImg) return false;
        if (forceMediaSync || !generateAiImages) return true;
        return newlyGeneratedSet.has(slug);
      })
    : allSlugs;

  let mediaUploaded = 0;
  const MEDIA_BATCH_SIZE = 40;
  for (let i = 0; i < slugList.length; i += MEDIA_BATCH_SIZE) {
    const chunk = slugList.slice(i, i + MEDIA_BATCH_SIZE);
    const batch = db.batch();
    for (const slug of chunk) {
      const imgPath = findImageFile(imagesDir, slug);
      const compressed = imgPath
        ? await compressImagePair(sharpFn, imgPath)
        : await generateFallbackCardPair(sharpFn, subcatMeta.get(slug));
      const mediaId = `subcat_${slug}`;
      batch.set(db.collection('media').doc(mediaId), {
        mediaId,
        shopId,
        targetType: 'product_photo',
        targetId: mediaId,
        fullDataUri: compressed.fullDataUri,
        thumbDataUri: compressed.thumbDataUri,
        fullBytes: compressed.fullBuf.length,
        thumbBytes: compressed.thumbBuf.length,
        mimeType: 'image/jpeg',
        isDeleted: false,
        createdAt: serverTimestamp,
        updatedAt: serverTimestamp,
      });
      mediaUploaded++;
    }
    await batch.commit();
    console.log(`Uploaded media batch ${mediaUploaded}/${slugList.length}`);
  }

  // 2. Upload all 1,192 products in batches of 400 (skipped when --media-only is set).
  let productsUploaded = 0;
  if (!mediaOnly) {
    const PROD_BATCH_SIZE = 400;
    for (let i = 0; i < products.length; i += PROD_BATCH_SIZE) {
      const chunk = products.slice(i, i + PROD_BATCH_SIZE);
      const batch = db.batch();
      for (const p of chunk) {
        batch.set(db.collection('products').doc(p.productId), {
          ...p.docData,
          createdAt: serverTimestamp,
          updatedAt: serverTimestamp,
        });
        productsUploaded++;
      }
      await batch.commit();
      console.log(`Uploaded product batch ${productsUploaded}/${products.length}`);
    }
  }

  console.log(`Import complete: ${mediaUploaded} media docs + ${productsUploaded} product docs written to shop ${shopId}.`);
}

const isDirectRun =
  process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isDirectRun) {
  runCli().catch((err) => {
    console.error('[import_csv_catalog ERROR]', err?.stack || err?.message || err);
    process.exit(1);
  });
}
