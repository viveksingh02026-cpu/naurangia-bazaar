#!/usr/bin/env node
/**
 * Naurangia Bazaar Static CDN Publisher (Firebase Spark + Cloudflare Pages)
 *
 * Modes:
 *   node scripts/publish_cdn.mjs                  # Incremental updatedAt sync (5-min overlap)
 *   node scripts/publish_cdn.mjs --reconcile      # Weekly lightweight reconcile (NO media blob reads)
 *   node scripts/publish_cdn.mjs --commit-state   # Promote pending_sync_state.json after deploy succeeds
 *
 * Safety & Cost Guarantees:
 * - Strict public-only JSON whitelist (NO sellerUid, email, verificationDocs, upiQrUrl, etc.).
 * - Hard read-unit cap: MAX_READ_UNITS_PER_RUN (default 20,000 Enterprise 4 KiB read units).
 * - Two-phase state commit: NEVER advances `lastSyncAt` until Cloudflare deploy succeeds.
 * - Zero-change detection: skips Cloudflare Direct Upload when output is unchanged.
 * - Weekly reconcile NEVER downloads `media` full/thumb base64 documents; it cleans orphaned
 *   image files locally by comparing active references from `shops` + `products`.
 */

import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);

export const DEFAULT_DATABASE_ID = '(default)';
export const DEFAULT_OVERLAP_MS = 5 * 60 * 1000; // 5 minutes
export const DEFAULT_MAX_READ_UNITS = 20000;
export const DEFAULT_MEDIA_BATCH_SIZE = 200;
export const ENTERPRISE_TRANCHE_BYTES = 4096; // 4 KiB per read unit

const JPEG_DATA_URI_RE = /^data:image\/jpeg;base64,([A-Za-z0-9+/=]+)$/;
const SAFE_ID_RE = /^[A-Za-z0-9_-]{1,128}$/;

export function isSafeId(id) {
  return typeof id === 'string' && SAFE_ID_RE.test(id);
}

/**
 * Estimates Firestore Enterprise read units (4 KiB tranches, rounded up per doc).
 * Returns at least 1 read unit even for 0-row queries.
 */
export function estimateDocReadUnits(docData) {
  const bytes = Buffer.byteLength(JSON.stringify(docData ?? {}), 'utf8');
  return Math.max(1, Math.ceil(bytes / ENTERPRISE_TRANCHE_BYTES));
}

/**
 * Strict public-only category serializer.
 */
export function serializePublicCategory(docId, data = {}, knownMediaIds = null) {
  const categoryId = String(data.categoryId || docId || '').trim();
  if (!isSafeId(categoryId)) return null;
  if (data.isDeleted === true || data.isActive === false) return null;
  const nameEn = String(data.nameEn || data.name || categoryId).trim();
  const inferredMediaId = `cat_${categoryId}_0`;
  const photoMediaId = isSafeId(data.photoMediaId)
    ? data.photoMediaId
    : (knownMediaIds?.has(inferredMediaId) ? inferredMediaId : null);
  const httpsImg = typeof data.imageUrl === 'string' && data.imageUrl.startsWith('https://')
    ? data.imageUrl.trim()
    : '';
  return {
    categoryId,
    nameEn,
    nameHi: String(data.nameHi || nameEn).trim(),
    iconKey: String(data.iconKey || categoryId).trim(),
    bgColorHex: String(data.bgColorHex || '').trim(),
    imageUrl: photoMediaId ? `/images/full/${photoMediaId}.jpg` : httpsImg,
    thumbUrl: photoMediaId ? `/images/thumb/${photoMediaId}.jpg` : httpsImg,
    photoMediaId,
    sortOrder: Number.isFinite(Number(data.sortOrder)) ? Number(data.sortOrder) : 0,
    updatedAt: toIsoString(data.updatedAt),
  };
}

/**
 * Strict public-only area serializer.
 */
export function serializePublicArea(docId, data = {}) {
  const areaId = String(data.areaId || docId || '').trim();
  if (!isSafeId(areaId)) return null;
  if (data.isDeleted === true || data.isActive === false) return null;
  return {
    areaId,
    nameEn: String(data.nameEn || data.name || '').trim(),
    nameHi: String(data.nameHi || data.nameEn || data.name || '').trim(),
    pinCode: String(data.pinCode || '').trim(),
    sortOrder: Number.isFinite(Number(data.sortOrder)) ? Number(data.sortOrder) : 0,
    bannerEnabled: data.bannerEnabled !== false,
    deliveryEnabled: data.deliveryEnabled !== false,
    ordersEnabled: data.ordersEnabled !== false,
    customNotice: String(data.customNotice || '').trim(),
  };
}

/**
 * Strict public-only shop serializer (NO sellerUid, email, verificationDocs, upiId/upiQrUrl).
 */
export function serializePublicShop(docId, data = {}, knownMediaIds = null) {
  const shopId = String(data.shopId || docId || '').trim();
  if (!isSafeId(shopId)) return null;
  if (
    data.isDeleted === true ||
    data.isActive !== true ||
    data.isApproved !== true ||
    data.storefrontPaused === true
  ) {
    return null;
  }
  const inferredLogoId = `shop_${shopId}_logo`;
  const inferredPosterId = `shop_${shopId}_poster`;
  const photoMediaId = isSafeId(data.photoMediaId)
    ? data.photoMediaId
    : (knownMediaIds?.has(inferredLogoId) ? inferredLogoId : null);
  const posterMediaId = isSafeId(data.posterMediaId)
    ? data.posterMediaId
    : (knownMediaIds?.has(inferredPosterId) ? inferredPosterId : null);
  const imageUrl = typeof data.imageUrl === 'string' && data.imageUrl.startsWith('https://')
    ? data.imageUrl.trim()
    : '';
  const posterUrl = typeof data.posterUrl === 'string' && data.posterUrl.startsWith('https://')
    ? data.posterUrl.trim()
    : '';

  return {
    shopId,
    areaId: String(data.areaId || '').trim(),
    areaName: String(data.areaName || '').trim(),
    categoryId: String(data.categoryId || '').trim(),
    categoryName: String(data.categoryName || '').trim(),
    name: String(data.name || '').trim(),
    nameHi: String(data.nameHi || '').trim(),
    address: String(data.address || '').trim(),
    landmark: String(data.landmark || '').trim(),
    phone: String(data.phone || '').trim(),
    whatsapp: String(data.whatsapp || '').trim(),
    openingHours: String(data.openingHours || '').trim(),
    description: String(data.description || '').trim(),
    isOpen: data.isOpen !== false,
    ratingAvg: Number.isFinite(Number(data.ratingAvg)) ? Number(data.ratingAvg) : 0,
    ratingCount: Number.isFinite(Number(data.ratingCount)) ? Number(data.ratingCount) : 0,
    photoUrl: photoMediaId ? `/images/full/${photoMediaId}.jpg` : imageUrl,
    thumbUrl: photoMediaId ? `/images/thumb/${photoMediaId}.jpg` : imageUrl,
    posterUrl: posterMediaId ? `/images/full/${posterMediaId}.jpg` : posterUrl,
    photoMediaId,
    posterMediaId,
    updatedAt: toIsoString(data.updatedAt),
  };
}

/**
 * Strict public-only product serializer (NO internal moderation/AI/seller fields).
 */
export function serializePublicProduct(docId, data = {}, knownMediaIds = null) {
  const productId = String(data.productId || docId || '').trim();
  const shopId = String(data.shopId || '').trim();
  if (!isSafeId(productId) || !isSafeId(shopId)) return null;
  if (
    data.isDeleted === true
    || data.isActive !== true
    || data.isModeratedBlocked === true
    || data.approvalStatus !== 'approved'
  ) {
    return null;
  }

  const inferredMediaId = `prod_${productId}_0`;
  const photoMediaId = isSafeId(data.photoMediaId)
    ? data.photoMediaId
    : (knownMediaIds?.has(inferredMediaId) ? inferredMediaId : null);
  const rawImg = typeof data.imageUrl === 'string' ? data.imageUrl.trim() : '';
  const extraImg = Array.isArray(data.imageUrls) && typeof data.imageUrls[0] === 'string'
    ? data.imageUrls[0].trim()
    : '';
  const fallbackHttps = rawImg.startsWith('https://')
    ? rawImg
    : (extraImg.startsWith('https://') ? extraImg : '');

  return {
    productId,
    shopId,
    name: String(data.name || '').trim(),
    nameHi: String(data.nameHi || '').trim(),
    brand: String(data.brand || '').trim(),
    categoryId: String(data.categoryId || '').trim(),
    price: Number.isFinite(Number(data.price)) ? Number(data.price) : 0,
    mrp: Number.isFinite(Number(data.mrp)) ? Number(data.mrp) : 0,
    discountPercent: Number.isFinite(Number(data.discountPercent)) ? Number(data.discountPercent) : 0,
    quantity: Number.isFinite(Number(data.quantity)) ? Number(data.quantity) : 1,
    unit: String(data.unit || '').trim(),
    stockStatus: String(data.stockStatus || 'in_stock').trim(),
    description: String(data.description || '').trim(),
    comparisonKey: String(data.comparisonKey || '').trim(),
    photoUrl: photoMediaId ? `/images/full/${photoMediaId}.jpg` : fallbackHttps,
    thumbUrl: photoMediaId ? `/images/thumb/${photoMediaId}.jpg` : fallbackHttps,
    photoMediaId,
    updatedAt: toIsoString(data.updatedAt),
  };
}

/**
 * Strict public-only promotional banner serializer.
 */
export function serializePublicBanner(docId, data = {}, knownMediaIds = null) {
  const bannerId = String(data.bannerId || docId || '').trim();
  if (!isSafeId(bannerId)) return null;
  if (data.isDeleted === true || data.isActive !== true) return null;

  const inferredMediaId = `banner_${bannerId}_0`;
  const photoMediaId = isSafeId(data.photoMediaId)
    ? data.photoMediaId
    : (knownMediaIds?.has(inferredMediaId) ? inferredMediaId : null);
  const imageUrl = typeof data.imageUrl === 'string' && data.imageUrl.startsWith('https://')
    ? data.imageUrl.trim()
    : '';

  return {
    bannerId,
    title: String(data.title || '').trim(),
    titleHi: String(data.titleHi || '').trim(),
    subtitle: String(data.subtitle || '').trim(),
    subtitleHi: String(data.subtitleHi || '').trim(),
    badgeText: String(data.badgeText || '').trim(),
    imageUrl: photoMediaId ? `/images/full/${photoMediaId}.jpg` : imageUrl,
    thumbUrl: photoMediaId ? `/images/thumb/${photoMediaId}.jpg` : imageUrl,
    photoMediaId,
    placement: String(data.placement || 'home_hero').trim(),
    targetType: String(data.targetType || 'none').trim(),
    targetId: String(data.targetId || '').trim(),
    targetLabel: String(data.targetLabel || '').trim(),
    areaId: String(data.areaId || '').trim(),
    sortOrder: Number.isFinite(Number(data.sortOrder)) ? Number(data.sortOrder) : 0,
    isActive: true,
    startDate: toIsoString(data.startDate),
    endDate: toIsoString(data.endDate),
    updatedAt: toIsoString(data.updatedAt),
  };
}

export function toIsoString(value) {
  if (!value) return null;
  if (typeof value === 'string') return value;
  if (value instanceof Date) return value.toISOString();
  if (typeof value.toDate === 'function') return value.toDate().toISOString();
  return null;
}

/**
 * Strict public-only Bazaar Feed item serializer (`seller_story`, `local_update`, `how_to_use`).
 */
export function serializePublicFeedItem(docId, data = {}, knownMediaIds = null) {
  const feedId = String(data.feedId || docId || '').trim();
  if (!isSafeId(feedId)) return null;
  if (data.isDeleted === true || data.isPublished !== true) return null;

  const inferredMediaId = `feed_${feedId}_0`;
  const photoMediaId = isSafeId(data.photoMediaId)
    ? data.photoMediaId
    : (knownMediaIds?.has(inferredMediaId) ? inferredMediaId : null);
  const httpsImg = typeof data.imageUrl === 'string' && data.imageUrl.startsWith('https://')
    ? data.imageUrl.trim()
    : '';
  const type = String(data.type || 'local_update').trim();
  const validType = ['seller_story', 'local_update', 'how_to_use'].includes(type)
    ? type
    : 'local_update';

  return {
    feedId,
    type: validType,
    title: String(data.title || '').trim(),
    titleHi: String(data.titleHi || '').trim(),
    summary: String(data.summary || '').trim(),
    content: String(data.content || '').trim(),
    imageUrl: photoMediaId ? `/images/full/${photoMediaId}.jpg` : httpsImg,
    thumbUrl: photoMediaId ? `/images/thumb/${photoMediaId}.jpg` : httpsImg,
    photoMediaId,
    youtubeUrl: String(data.youtubeUrl || '').trim(),
    linkedShopId: data.linkedShopId ? String(data.linkedShopId).trim() : '',
    area: String(data.area || 'all').trim() || 'all',
    isPublished: true,
    priority: Number.isFinite(Number(data.priority)) ? Number(data.priority) : 0,
    createdAt: toIsoString(data.createdAt),
    updatedAt: toIsoString(data.updatedAt),
  };
}

/**
 * Strict public-only Daily Spotlight serializer (`settings/daily_spotlight`).
 */
export function serializePublicSpotlight(data = {}, knownMediaIds = null) {
  const rawShop = data?.shopOfTheDay && typeof data.shopOfTheDay === 'object'
    ? data.shopOfTheDay
    : {};
  const shopId = String(rawShop.shopId || '').trim();
  const shopMediaId = isSafeId(shopId)
    ? (knownMediaIds?.has(`spotlight_shop_${shopId}`)
        ? `spotlight_shop_${shopId}`
        : (knownMediaIds?.has(`shop_${shopId}_logo`) ? `shop_${shopId}_logo` : null))
    : null;
  const shopHttps = typeof rawShop.imageUrl === 'string' && rawShop.imageUrl.startsWith('https://')
    ? rawShop.imageUrl.trim()
    : '';

  const rawProd = data?.productOfTheDay && typeof data.productOfTheDay === 'object'
    ? data.productOfTheDay
    : {};
  const productId = String(rawProd.productId || '').trim();
  const prodMediaId = isSafeId(productId)
    ? (knownMediaIds?.has(`spotlight_product_${productId}`)
        ? `spotlight_product_${productId}`
        : (knownMediaIds?.has(`prod_${productId}_0`) ? `prod_${productId}_0` : null))
    : null;
  const prodHttps = typeof rawProd.imageUrl === 'string' && rawProd.imageUrl.startsWith('https://')
    ? rawProd.imageUrl.trim()
    : '';

  const price = Number.isFinite(Number(rawProd.price)) ? Math.max(0, Number(rawProd.price)) : 0;
  const mrp = Number.isFinite(Number(rawProd.mrp)) ? Math.max(price, Number(rawProd.mrp)) : price;

  return {
    shopOfTheDay: {
      shopId,
      shopName: String(rawShop.shopName || '').trim(),
      area: String(rawShop.area || '').trim(),
      tagline: String(rawShop.tagline || '').trim(),
      taglineHi: String(rawShop.taglineHi || '').trim(),
      imageUrl: shopMediaId ? `/images/full/${shopMediaId}.jpg` : shopHttps,
      isActive: rawShop.isActive === true,
      updatedAt: toIsoString(rawShop.updatedAt),
    },
    productOfTheDay: {
      productId,
      shopId: String(rawProd.shopId || '').trim(),
      shopName: String(rawProd.shopName || '').trim(),
      productName: String(rawProd.productName || '').trim(),
      price,
      mrp,
      imageUrl: prodMediaId ? `/images/thumb/${prodMediaId}.jpg` : prodHttps,
      area: String(rawProd.area || '').trim(),
      isActive: rawProd.isActive === true,
      updatedAt: toIsoString(rawProd.updatedAt),
    },
    updatedAt: toIsoString(data?.updatedAt),
  };
}

export function parseJpegDataUri(uri) {
  if (typeof uri !== 'string') return null;
  const m = JPEG_DATA_URI_RE.exec(uri.trim());
  if (!m) return null;
  return Buffer.from(m[1], 'base64');
}

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function readJsonIfExists(filePath, fallback) {
  if (!fs.existsSync(filePath)) return fallback;
  return JSON.parse(fs.readFileSync(filePath, 'utf8'));
}

function writeJsonIfChanged(filePath, value) {
  ensureDir(path.dirname(filePath));
  const next = JSON.stringify(value, null, 2) + '\n';
  if (fs.existsSync(filePath)) {
    const prev = fs.readFileSync(filePath, 'utf8');
    if (prev === next) return false;
  }
  fs.writeFileSync(filePath, next, 'utf8');
  return true;
}

function writeFileIfChanged(filePath, buf) {
  ensureDir(path.dirname(filePath));
  if (fs.existsSync(filePath)) {
    const prev = fs.readFileSync(filePath);
    if (Buffer.compare(prev, buf) === 0) return false;
  }
  fs.writeFileSync(filePath, buf);
  return true;
}

function removeFileIfExists(filePath) {
  if (fs.existsSync(filePath)) {
    fs.unlinkSync(filePath);
    return true;
  }
  return false;
}

export function stripVolatileTimestamps(value) {
  if (Array.isArray(value)) {
    return value.map(stripVolatileTimestamps);
  }
  if (value && typeof value === 'object') {
    const sorted = {};
    for (const key of Object.keys(value).sort()) {
      if (key === 'generatedAt' || key === 'publishedAt') continue;
      sorted[key] = stripVolatileTimestamps(value[key]);
    }
    return sorted;
  }
  return value;
}

function collectFilesRecursively(rootDir, baseDir = rootDir) {
  if (!fs.existsSync(rootDir)) return [];
  const entries = fs.readdirSync(rootDir, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const fullPath = path.join(rootDir, entry.name);
    if (entry.isDirectory()) {
      files.push(...collectFilesRecursively(fullPath, baseDir));
    } else if (entry.isFile()) {
      const rel = path.relative(baseDir, fullPath).split(path.sep).join('/');
      files.push({ rel, fullPath });
    }
  }
  return files;
}

/**
 * Computes a deterministic SHA-256 hash over all CDN output artifacts
 * (`data/` JSONs excluding `data/manifest.json`, plus `images/`),
 * stripping volatile `generatedAt`/`publishedAt` fields so timestamp-only
 * reruns never trigger unnecessary Cloudflare Pages deployments.
 */
export function computeOutputContentHash(outDir) {
  const hash = crypto.createHash('sha256');
  const legalFiles = [
    'privacy-policy.html',
    'account-deletion.html',
    path.join('privacy-policy', 'index.html'),
    path.join('account-deletion', 'index.html'),
  ]
    .map((rel) => ({ rel: rel.split(path.sep).join('/'), fullPath: path.join(outDir, rel) }))
    .filter((f) => fs.existsSync(f.fullPath));

  const files = [
    ...collectFilesRecursively(path.join(outDir, 'data'), outDir)
      .filter((f) => f.rel !== 'data/manifest.json'),
    ...collectFilesRecursively(path.join(outDir, 'images'), outDir),
    ...legalFiles,
  ].sort((a, b) => a.rel.localeCompare(b.rel));

  for (const file of files) {
    hash.update(file.rel);
    hash.update('\0');
    if (file.rel.endsWith('.json')) {
      try {
        const parsed = JSON.parse(fs.readFileSync(file.fullPath, 'utf8'));
        hash.update(JSON.stringify(stripVolatileTimestamps(parsed)));
      } catch {
        hash.update(fs.readFileSync(file.fullPath));
      }
    } else {
      hash.update(fs.readFileSync(file.fullPath));
    }
    hash.update('\n');
  }
  return hash.digest('hex');
}

export function collectActiveMediaIds(
  shopsMap,
  productsMap,
  bannersMap = {},
  feedMap = {},
  spotlight = null,
  categoriesMap = {},
) {
  const active = new Set();
  const extractFromUrl = (url) => {
    if (typeof url !== 'string') return;
    const m = /^\/images\/(?:full|thumb)\/([A-Za-z0-9_-]{1,128})\.jpg$/.exec(url);
    if (m) active.add(m[1]);
  };
  for (const cat of Object.values(categoriesMap)) {
    if (isSafeId(cat.photoMediaId)) active.add(cat.photoMediaId);
    extractFromUrl(cat.imageUrl);
    extractFromUrl(cat.thumbUrl);
  }
  for (const shop of Object.values(shopsMap)) {
    if (isSafeId(shop.photoMediaId)) active.add(shop.photoMediaId);
    if (isSafeId(shop.posterMediaId)) active.add(shop.posterMediaId);
    extractFromUrl(shop.photoUrl);
    extractFromUrl(shop.thumbUrl);
    extractFromUrl(shop.posterUrl);
  }
  for (const prod of Object.values(productsMap)) {
    if (isSafeId(prod.photoMediaId)) active.add(prod.photoMediaId);
    extractFromUrl(prod.photoUrl);
    extractFromUrl(prod.thumbUrl);
  }
  for (const banner of Object.values(bannersMap)) {
    if (isSafeId(banner.photoMediaId)) active.add(banner.photoMediaId);
    extractFromUrl(banner.imageUrl);
    extractFromUrl(banner.thumbUrl);
  }
  for (const item of Object.values(feedMap)) {
    if (isSafeId(item.photoMediaId)) active.add(item.photoMediaId);
    extractFromUrl(item.imageUrl);
    extractFromUrl(item.thumbUrl);
  }
  if (spotlight) {
    extractFromUrl(spotlight.shopOfTheDay?.imageUrl);
    extractFromUrl(spotlight.productOfTheDay?.imageUrl);
  }
  return active;
}

/**
 * Pure core build step: merges delta records into previous snapshot maps,
 * writes strictly whitelisted static JSON + image files, removes deleted/inactive
 * entries, and returns `{ changed, stats, nextState }`.
 */
export function applyDeltaAndWriteDist({
  outDir,
  stateDir,
  prevState,
  deltaAreas = [],
  deltaCategories = [],
  deltaShops = [],
  deltaProducts = [],
  deltaBanners = [],
  deltaFeed = [],
  deltaMedia = [],
  dailySpotlight = null,
  uiControls = null,
  reconcile = false,
  mediaCursor = null,
  mediaComplete = true,
  runStartedAtIso = new Date().toISOString(),
}) {
  const dataDir = path.join(outDir, 'data');
  const areasDir = path.join(dataDir, 'areas');
  const catalogsDir = path.join(dataDir, 'catalogs');
  const fullImgDir = path.join(outDir, 'images', 'full');
  const thumbImgDir = path.join(outDir, 'images', 'thumb');
  ensureDir(areasDir);
  ensureDir(catalogsDir);
  ensureDir(fullImgDir);
  ensureDir(thumbImgDir);

  // Load current state maps (or start fresh on reconcile).
  const areasMap = reconcile ? {} : { ...(prevState.areas || {}) };
  const categoriesMap = reconcile ? {} : { ...(prevState.categories || {}) };
  const shopsMap = reconcile ? {} : { ...(prevState.shops || {}) };
  const productsMap = reconcile ? {} : { ...(prevState.products || {}) };
  const bannersMap = reconcile ? {} : { ...(prevState.banners || {}) };
  const feedMap = reconcile ? {} : { ...(prevState.feed || {}) };

  let filesChanged = 0;

  // Track known media IDs (existing on disk + deltaMedia) so deterministic IDs
  // from app-created shops/products/banners resolve cleanly.
  const knownMediaIds = new Set();
  for (const dir of [fullImgDir, thumbImgDir]) {
    if (!fs.existsSync(dir)) continue;
    for (const file of fs.readdirSync(dir)) {
      if (file.endsWith('.jpg')) {
        knownMediaIds.add(file.slice(0, -4));
      }
    }
  }

  // Fallback helper: if media/{id} wasn't written yet (e.g. legacy doc or pre-fix rules),
  // materialize /images/{full,thumb}/{id}.jpg from an inline JPEG data URI on the entity doc.
  const materializeInlineJpegIfMissing = (mediaId, candidates) => {
    if (!isSafeId(mediaId) || knownMediaIds.has(mediaId)) return;
    for (const raw of candidates) {
      const buf = parseJpegDataUri(raw);
      if (buf && buf.length > 0 && buf.length <= 280 * 1024) {
        if (writeFileIfChanged(path.join(fullImgDir, `${mediaId}.jpg`), buf)) {
          filesChanged += 1;
        }
        if (writeFileIfChanged(path.join(thumbImgDir, `${mediaId}.jpg`), buf)) {
          filesChanged += 1;
        }
        knownMediaIds.add(mediaId);
        return;
      }
    }
  };

  // 1. Apply media delta first (skipped on weekly reconcile — ZERO media blob reads!).
  if (!reconcile) {
    for (const rec of deltaMedia) {
      const id = rec.data?.mediaId || rec.id;
      if (!isSafeId(id)) continue;
      const fullPath = path.join(fullImgDir, `${id}.jpg`);
      const thumbPath = path.join(thumbImgDir, `${id}.jpg`);
      if (rec.data?.isDeleted === true) {
        knownMediaIds.delete(id);
        if (removeFileIfExists(fullPath)) filesChanged += 1;
        if (removeFileIfExists(thumbPath)) filesChanged += 1;
        continue;
      }
      const fullBuf = parseJpegDataUri(rec.data?.fullDataUri);
      const thumbBuf = parseJpegDataUri(rec.data?.thumbDataUri);
      let wroteMedia = false;
      if (fullBuf && fullBuf.length <= 100 * 1024) {
        if (writeFileIfChanged(fullPath, fullBuf)) filesChanged += 1;
        wroteMedia = true;
      }
      if (thumbBuf && thumbBuf.length <= 10 * 1024) {
        if (writeFileIfChanged(thumbPath, thumbBuf)) filesChanged += 1;
        wroteMedia = true;
      }
      if (wroteMedia) {
        knownMediaIds.add(id);
      }
    }
  }

  // 2. Apply areas & categories delta.
  for (const rec of deltaAreas) {
    const id = rec.data?.areaId || rec.id;
    if (!isSafeId(id)) continue;
    const pub = serializePublicArea(id, rec.data);
    if (pub) {
      areasMap[id] = pub;
    } else {
      delete areasMap[id];
    }
  }
  for (const rec of deltaCategories) {
    const id = rec.data?.categoryId || rec.id;
    if (!isSafeId(id)) continue;
    if (rec.data?.isDeleted !== true && rec.data?.isActive !== false) {
      materializeInlineJpegIfMissing(
        isSafeId(rec.data?.photoMediaId) ? rec.data.photoMediaId : `cat_${id}_0`,
        [rec.data?.imageUrl],
      );
    }
    const pub = serializePublicCategory(id, rec.data, knownMediaIds);
    if (pub) {
      categoriesMap[id] = pub;
    } else {
      delete categoriesMap[id];
    }
  }

  // 3. Apply shops delta (materialize inline JPEG fallback if media doc missing).
  for (const rec of deltaShops) {
    const id = rec.data?.shopId || rec.id;
    if (!isSafeId(id)) continue;
    if (rec.data?.isDeleted !== true && rec.data?.isActive === true && rec.data?.isApproved === true && rec.data?.storefrontPaused !== true) {
      materializeInlineJpegIfMissing(
        isSafeId(rec.data?.photoMediaId) ? rec.data.photoMediaId : `shop_${id}_logo`,
        [rec.data?.imageUrl],
      );
      materializeInlineJpegIfMissing(
        isSafeId(rec.data?.posterMediaId) ? rec.data.posterMediaId : `shop_${id}_poster`,
        [rec.data?.posterUrl],
      );
    }
    const pub = serializePublicShop(id, rec.data, knownMediaIds);
    if (pub) {
      shopsMap[id] = pub;
    } else {
      delete shopsMap[id];
    }
  }

  // 4. Apply products delta (materialize inline JPEG fallback if media doc missing).
  for (const rec of deltaProducts) {
    const id = rec.data?.productId || rec.id;
    if (!isSafeId(id)) continue;
    if (rec.data?.isDeleted !== true && rec.data?.isActive === true && rec.data?.isModeratedBlocked !== true && rec.data?.approvalStatus === 'approved') {
      const extraImg = Array.isArray(rec.data?.imageUrls) ? rec.data.imageUrls[0] : undefined;
      materializeInlineJpegIfMissing(
        isSafeId(rec.data?.photoMediaId) ? rec.data.photoMediaId : `prod_${id}_0`,
        [rec.data?.imageUrl, extraImg],
      );
    }
    const pub = serializePublicProduct(id, rec.data, knownMediaIds);
    if (pub) {
      productsMap[id] = pub;
    } else {
      delete productsMap[id];
    }
  }

  // 5. Apply banners delta (materialize inline JPEG fallback if media doc missing).
  for (const rec of deltaBanners) {
    const id = rec.data?.bannerId || rec.id;
    if (!isSafeId(id)) continue;
    if (rec.data?.isDeleted !== true && rec.data?.isActive === true) {
      materializeInlineJpegIfMissing(
        isSafeId(rec.data?.photoMediaId) ? rec.data.photoMediaId : `banner_${id}_0`,
        [rec.data?.imageUrl],
      );
    }
    const pub = serializePublicBanner(id, rec.data, knownMediaIds);
    if (pub) {
      bannersMap[id] = pub;
    } else {
      delete bannersMap[id];
    }
  }

  // Refresh media references for existing maps (both adding newly arrived media AND clearing deleted media).
  for (const cat of Object.values(categoriesMap)) {
    const catMediaId = cat.photoMediaId || `cat_${cat.categoryId}_0`;
    if (knownMediaIds.has(catMediaId)) {
      cat.photoMediaId = catMediaId;
      cat.imageUrl = `/images/full/${catMediaId}.jpg`;
      cat.thumbUrl = `/images/thumb/${catMediaId}.jpg`;
    } else if (cat.photoMediaId) {
      cat.photoMediaId = null;
      cat.imageUrl = '';
      cat.thumbUrl = '';
    }
  }
  for (const shop of Object.values(shopsMap)) {
    const logoId = shop.photoMediaId || `shop_${shop.shopId}_logo`;
    if (knownMediaIds.has(logoId)) {
      shop.photoMediaId = logoId;
      shop.photoUrl = `/images/full/${logoId}.jpg`;
      shop.thumbUrl = `/images/thumb/${logoId}.jpg`;
    } else if (shop.photoMediaId) {
      shop.photoMediaId = null;
      shop.photoUrl = '';
      shop.thumbUrl = '';
    }
    const posterId = shop.posterMediaId || `shop_${shop.shopId}_poster`;
    if (knownMediaIds.has(posterId)) {
      shop.posterMediaId = posterId;
      shop.posterUrl = `/images/full/${posterId}.jpg`;
    } else if (shop.posterMediaId) {
      shop.posterMediaId = null;
      shop.posterUrl = '';
    }
  }
  for (const prod of Object.values(productsMap)) {
    const prodMediaId = prod.photoMediaId || `prod_${prod.productId}_0`;
    if (knownMediaIds.has(prodMediaId)) {
      prod.photoMediaId = prodMediaId;
      prod.photoUrl = `/images/full/${prodMediaId}.jpg`;
      prod.thumbUrl = `/images/thumb/${prodMediaId}.jpg`;
    } else if (prod.photoMediaId) {
      prod.photoMediaId = null;
      prod.photoUrl = '';
      prod.thumbUrl = '';
    }
  }
  for (const banner of Object.values(bannersMap)) {
    const bannerMediaId = banner.photoMediaId || `banner_${banner.bannerId}_0`;
    if (knownMediaIds.has(bannerMediaId)) {
      banner.photoMediaId = bannerMediaId;
      banner.imageUrl = `/images/full/${bannerMediaId}.jpg`;
      banner.thumbUrl = `/images/thumb/${bannerMediaId}.jpg`;
    } else if (banner.photoMediaId) {
      banner.photoMediaId = null;
      banner.imageUrl = '';
      banner.thumbUrl = '';
    }
  }

  // 6. Remove products belonging to shops that are no longer active/approved.
  for (const [productId, prod] of Object.entries(productsMap)) {
    if (!shopsMap[prod.shopId]) {
      delete productsMap[productId];
    }
  }

  // 6b. Apply bazaar_feed & daily_spotlight deltas before orphan check.
  for (const rec of deltaFeed) {
    const id = rec.data?.feedId || rec.id;
    if (!isSafeId(id)) continue;
    if (rec.data?.isDeleted !== true && rec.data?.isPublished === true) {
      materializeInlineJpegIfMissing(
        isSafeId(rec.data?.photoMediaId) ? rec.data.photoMediaId : `feed_${id}_0`,
        [rec.data?.imageUrl],
      );
    }
    const pub = serializePublicFeedItem(id, rec.data, knownMediaIds);
    if (pub) {
      feedMap[id] = pub;
    } else {
      delete feedMap[id];
    }
  }
  for (const item of Object.values(feedMap)) {
    const feedMediaId = item.photoMediaId || `feed_${item.feedId}_0`;
    if (knownMediaIds.has(feedMediaId)) {
      item.photoMediaId = feedMediaId;
      item.imageUrl = `/images/full/${feedMediaId}.jpg`;
      item.thumbUrl = `/images/thumb/${feedMediaId}.jpg`;
    } else if (item.photoMediaId) {
      item.photoMediaId = null;
      item.imageUrl = '';
      item.thumbUrl = '';
    }
  }

  let nextSpotlight = prevState.dailySpotlight || serializePublicSpotlight({}, knownMediaIds);
  if (dailySpotlight && typeof dailySpotlight === 'object') {
    const sShopId = String(dailySpotlight?.shopOfTheDay?.shopId || '').trim();
    if (dailySpotlight?.shopOfTheDay?.isActive === true && isSafeId(sShopId)) {
      materializeInlineJpegIfMissing(`spotlight_shop_${sShopId}`, [dailySpotlight.shopOfTheDay.imageUrl]);
    }
    const sProdId = String(dailySpotlight?.productOfTheDay?.productId || '').trim();
    if (dailySpotlight?.productOfTheDay?.isActive === true && isSafeId(sProdId)) {
      materializeInlineJpegIfMissing(`spotlight_product_${sProdId}`, [dailySpotlight.productOfTheDay.imageUrl]);
    }
    nextSpotlight = serializePublicSpotlight(dailySpotlight, knownMediaIds);
  }

  // 7. On weekly reconcile, delete orphaned image files ONLY when explicitly enabled
  // AND at least one active media reference exists.
  let orphanedRemoved = 0;
  const allowOrphanPrune = process.env.ENABLE_ORPHAN_PRUNE === 'true';
  if (reconcile && allowOrphanPrune) {
    const activeMedia = collectActiveMediaIds(
      shopsMap,
      productsMap,
      bannersMap,
      feedMap,
      nextSpotlight,
      categoriesMap,
    );
    if (activeMedia.size > 0) {
      for (const dir of [fullImgDir, thumbImgDir]) {
        if (!fs.existsSync(dir)) continue;
        for (const file of fs.readdirSync(dir)) {
          if (!file.endsWith('.jpg')) continue;
          const id = file.slice(0, -4);
          if (!activeMedia.has(id)) {
            fs.unlinkSync(path.join(dir, file));
            orphanedRemoved += 1;
            filesChanged += 1;
          }
        }
      }
    } else {
      console.log('[reconcile] Skipping orphan image prune: no photoMediaId references present yet.');
    }
  } else if (reconcile) {
    console.log('[reconcile] Orphan image prune disabled (set ENABLE_ORPHAN_PRUNE=true once photoMediaId is live).');
  }

  // 7. Write areas_list.json & categories.json.
  const sortedAreas = Object.values(areasMap).sort(
    (a, b) => a.sortOrder - b.sortOrder || a.nameEn.localeCompare(b.nameEn),
  );
  if (writeJsonIfChanged(path.join(dataDir, 'areas_list.json'), { areas: sortedAreas })) {
    filesChanged += 1;
  }
  const sortedCategories = Object.values(categoriesMap).sort(
    (a, b) => a.sortOrder - b.sortOrder || a.nameEn.localeCompare(b.nameEn),
  );
  if (writeJsonIfChanged(path.join(dataDir, 'categories.json'), { categories: sortedCategories })) {
    filesChanged += 1;
  }

  // 8. Group shops by areaId & write areas/{areaId}.json; remove stale area files.
  const shopsByArea = new Map();
  for (const area of sortedAreas) {
    shopsByArea.set(area.areaId, []);
  }
  for (const shop of Object.values(shopsMap)) {
    if (!shopsByArea.has(shop.areaId)) continue;
    shopsByArea.get(shop.areaId).push(shop);
  }
  const activeAreaFiles = new Set();
  for (const [areaId, list] of shopsByArea.entries()) {
    list.sort((a, b) => a.name.localeCompare(b.name));
    const fname = `${areaId}.json`;
    activeAreaFiles.add(fname);
    if (writeJsonIfChanged(path.join(areasDir, fname), { areaId, shops: list })) {
      filesChanged += 1;
    }
  }
  for (const f of fs.readdirSync(areasDir)) {
    if (f.endsWith('.json') && !activeAreaFiles.has(f)) {
      fs.unlinkSync(path.join(areasDir, f));
      filesChanged += 1;
    }
  }

  // 9. Group products by shopId & write catalogs/{shopId}.json; remove stale catalog files.
  const productsByShop = new Map();
  for (const shopId of Object.keys(shopsMap)) {
    productsByShop.set(shopId, []);
  }
  for (const prod of Object.values(productsMap)) {
    if (!productsByShop.has(prod.shopId)) continue;
    productsByShop.get(prod.shopId).push(prod);
  }
  const activeCatalogFiles = new Set();
  for (const [shopId, list] of productsByShop.entries()) {
    list.sort((a, b) => a.name.localeCompare(b.name));
    const fname = `${shopId}.json`;
    activeCatalogFiles.add(fname);
    if (writeJsonIfChanged(path.join(catalogsDir, fname), { shopId, products: list })) {
      filesChanged += 1;
    }
  }
  for (const f of fs.readdirSync(catalogsDir)) {
    if (f.endsWith('.json') && !activeCatalogFiles.has(f)) {
      fs.unlinkSync(path.join(catalogsDir, f));
      filesChanged += 1;
    }
  }

  // 10. Write banners.json & bazaar_feed.json & daily_spotlight.json.
  const sortedBanners = Object.values(bannersMap).sort(
    (a, b) => a.sortOrder - b.sortOrder || a.title.localeCompare(b.title),
  );
  if (writeJsonIfChanged(path.join(dataDir, 'banners.json'), { banners: sortedBanners })) {
    filesChanged += 1;
  }

  const sortedFeed = Object.values(feedMap).sort((a, b) => {
    if (b.priority !== a.priority) return b.priority - a.priority;
    return String(b.createdAt || '').localeCompare(String(a.createdAt || ''));
  });
  if (writeJsonIfChanged(path.join(dataDir, 'bazaar_feed.json'), { items: sortedFeed })) {
    filesChanged += 1;
  }

  if (writeJsonIfChanged(path.join(dataDir, 'daily_spotlight.json'), nextSpotlight)) {
    filesChanged += 1;
  }

  // 10b. Write ui_controls.json (0 Firestore reads for customer CDN mode).
  if (uiControls && typeof uiControls === 'object') {
    const serializedControls = {
      configVersion: Number.isFinite(Number(uiControls.configVersion))
        ? Number(uiControls.configVersion)
        : 1,
      updatedByUid: String(uiControls.updatedByUid || '').trim(),
      updatedAt: toIsoString(uiControls.updatedAt),
      global: uiControls.global || {},
      customer: uiControls.customer || {},
      seller: uiControls.seller || {},
      overrides: uiControls.overrides || {},
    };
    if (writeJsonIfChanged(path.join(dataDir, 'ui_controls.json'), serializedControls)) {
      filesChanged += 1;
    }
  }

  // 10c. Copy static legal pages (privacy-policy & account-deletion) for Play Console URLs.
  const repoWebDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'web');
  for (const page of [
    { file: 'privacy-policy.html', slug: 'privacy-policy' },
    { file: 'account-deletion.html', slug: 'account-deletion' },
  ]) {
    const srcPath = path.join(repoWebDir, page.file);
    if (!fs.existsSync(srcPath)) continue;
    const htmlBuf = fs.readFileSync(srcPath);
    if (writeFileIfChanged(path.join(outDir, page.file), htmlBuf)) {
      filesChanged += 1;
    }
    const cleanDir = path.join(outDir, page.slug);
    ensureDir(cleanDir);
    if (writeFileIfChanged(path.join(cleanDir, 'index.html'), htmlBuf)) {
      filesChanged += 1;
    }
  }

  // 11. Compute deterministic contentHash across all output JSONs (ignoring timestamps) & images,
  //     and write manifest.json when content changed or manifest lacks/mismatches contentHash.
  const contentHash = computeOutputContentHash(outDir);
  const manifestPath = path.join(dataDir, 'manifest.json');
  const existingManifest = readJsonIfExists(manifestPath, null);
  const needsManifestWrite =
    filesChanged > 0 ||
    !existingManifest ||
    existingManifest.contentHash !== contentHash;

  if (needsManifestWrite) {
    writeJsonIfChanged(manifestPath, {
      version: contentHash.slice(0, 12),
      contentHash,
      publishedAt: runStartedAtIso,
      areasCount: sortedAreas.length,
      categoriesCount: sortedCategories.length,
      shopsCount: Object.keys(shopsMap).length,
      productsCount: Object.keys(productsMap).length,
      bannersCount: sortedBanners.length,
      feedCount: sortedFeed.length,
      hasSpotlight: Boolean(
        nextSpotlight.shopOfTheDay?.isActive || nextSpotlight.productOfTheDay?.isActive,
      ),
    });
    if (filesChanged === 0) filesChanged = 1;
  }

  // Two-phase state:
  // - Save `pending_sync_state.json` so `lastSyncAt` only advances AFTER Cloudflare deploy succeeds.
  // - Keep `mediaCursor` when `mediaComplete === false` so the next run resumes right where it stopped.
  const nextLastSyncAt = mediaComplete
    ? (prevState.mediaCursorSinceAt || runStartedAtIso)
    : (prevState.lastSyncAt || null);
  const nextState = {
    lastSyncAt: nextLastSyncAt,
    lastReconcileAt: reconcile ? runStartedAtIso : (prevState.lastReconcileAt || null),
    mediaCursor: mediaComplete ? null : (mediaCursor || null),
    mediaCursorSinceAt: mediaComplete ? null : (prevState.mediaCursorSinceAt || runStartedAtIso),
    pendingDeploy: filesChanged > 0,
    areas: areasMap,
    categories: categoriesMap,
    shops: shopsMap,
    products: productsMap,
    banners: bannersMap,
    feed: feedMap,
    dailySpotlight: nextSpotlight,
  };
  ensureDir(stateDir);
  fs.writeFileSync(
    path.join(stateDir, 'pending_sync_state.json'),
    JSON.stringify(nextState, null, 2) + '\n',
    'utf8',
  );

  return {
    changed: filesChanged > 0,
    filesChanged,
    orphanedRemoved,
    contentHash,
    areasCount: sortedAreas.length,
    categoriesCount: sortedCategories.length,
    shopsCount: Object.keys(shopsMap).length,
    productsCount: Object.keys(productsMap).length,
    bannersCount: sortedBanners.length,
    feedCount: sortedFeed.length,
    mediaComplete,
    nextState,
  };
}

function writeGithubOutput(key, value) {
  const out = process.env.GITHUB_OUTPUT;
  if (out) {
    fs.appendFileSync(out, `${key}=${value}\n`, 'utf8');
  }
}

async function fetchCollectionWithBudget({ db, name, sinceDate, reconcile, remainingBudget }) {
  if (remainingBudget <= 0) {
    throw new Error(`Read-unit budget exceeded BEFORE querying ${name}. Aborting safely.`);
  }
  const col = db.collection(name);
  const query = reconcile || !sinceDate
    ? col
    : col.where('updatedAt', '>', sinceDate).orderBy('updatedAt', 'asc');

  const snap = await query.get();
  const docs = [];
  let readUnits = 0;

  if (snap.empty) {
    readUnits = 1; // minimum 1 read unit per query
  } else {
    for (const docSnap of snap.docs) {
      const data = docSnap.data() || {};
      readUnits += estimateDocReadUnits(data);
      docs.push({ id: docSnap.id, data });
    }
  }

  console.log(
    `[query] ${name} (${reconcile || !sinceDate ? 'full' : `updatedAt>${sinceDate.toISOString()}`}): ` +
      `docs=${docs.length}, estReadUnits=${readUnits}`,
  );

  if (readUnits > remainingBudget) {
    throw new Error(
      `Read-unit cap exceeded on ${name}: used=${readUnits} > remaining=${remainingBudget}. ` +
        `Aborting safely and keeping lastSyncAt unchanged.`,
    );
  }
  return { docs, readUnits };
}

/**
 * Fetches ONE resumable batch of `media` documents (default 200 docs/run) ordered by
 * `(updatedAt ASC, __name__ ASC)` so initial 600+ photo publishes never exceed the
 * 20,000 Enterprise read-unit cap. Stops cleanly BEFORE exceeding `remainingBudget`.
 */
export async function fetchMediaBatchWithCursor({
  col,
  sinceDate,
  cursor,
  batchSize = DEFAULT_MEDIA_BATCH_SIZE,
  remainingBudget = DEFAULT_MAX_READ_UNITS,
  fieldPathDocumentId,
}) {
  if (remainingBudget <= 0) {
    return { docs: [], readUnits: 0, nextCursor: cursor || null, hasMore: true, hitBudgetCap: true };
  }

  let q = sinceDate
    ? col.where('updatedAt', '>', sinceDate)
    : col;

  q = q.orderBy('updatedAt', 'asc');
  if (fieldPathDocumentId) {
    q = q.orderBy(fieldPathDocumentId, 'asc');
  }
  if (cursor && cursor.updatedAtIso) {
    const cursorDate = new Date(cursor.updatedAtIso);
    q = cursor.docId && fieldPathDocumentId
      ? q.startAfter(cursorDate, cursor.docId)
      : q.startAfter(cursorDate);
  }
  q = q.limit(batchSize);

  const snap = await q.get();
  if (snap.empty) {
    return { docs: [], readUnits: 1, nextCursor: null, hasMore: false, hitBudgetCap: false };
  }

  const docs = [];
  let readUnits = 0;
  let lastDoc = null;
  let hitBudgetCap = false;

  for (const docSnap of snap.docs) {
    const data = docSnap.data() || {};
    const cost = estimateDocReadUnits(data);
    if (readUnits + cost > remainingBudget && docs.length > 0) {
      hitBudgetCap = true;
      break;
    }
    readUnits += cost;
    docs.push({ id: docSnap.id, data });
    lastDoc = {
      docId: docSnap.id,
      updatedAtIso: toIsoString(data.updatedAt),
    };
  }

  const hasMore = hitBudgetCap || snap.docs.length === batchSize;
  const nextCursor = hasMore ? lastDoc : null;

  console.log(
    `[query] media batch (limit=${batchSize}, startCursor=${cursor?.docId || 'none'}): ` +
      `docs=${docs.length}, estReadUnits=${readUnits}, hasMore=${hasMore}, hitBudgetCap=${hitBudgetCap}`,
  );
  return { docs, readUnits, nextCursor, hasMore, hitBudgetCap };
}

async function runCli() {
  const outDir = path.resolve(process.env.CDN_OUT_DIR || 'cdn-dist');
  const stateDir = path.resolve(process.env.CDN_STATE_DIR || 'cdn-state-meta');
  const databaseId = process.env.FIRESTORE_DATABASE_ID || DEFAULT_DATABASE_ID;
  const maxReadUnits = Number(process.env.MAX_READ_UNITS_PER_RUN || DEFAULT_MAX_READ_UNITS);
  const overlapMs = Number(process.env.SYNC_OVERLAP_MS || DEFAULT_OVERLAP_MS);
  const mediaBatchSize = Number(process.env.MEDIA_BATCH_SIZE || DEFAULT_MEDIA_BATCH_SIZE);

  // Called ONLY AFTER Cloudflare Pages deploy succeeds.
  if (process.argv.includes('--commit-state')) {
    const pendingPath = path.join(stateDir, 'pending_sync_state.json');
    const finalPath = path.join(stateDir, 'sync_state.json');
    if (fs.existsSync(pendingPath)) {
      const pending = JSON.parse(fs.readFileSync(pendingPath, 'utf8'));
      pending.pendingDeploy = false;
      fs.writeFileSync(finalPath, JSON.stringify(pending, null, 2) + '\n', 'utf8');
      fs.unlinkSync(pendingPath);
      console.log(`Promoted pending_sync_state.json -> ${finalPath} (pendingDeploy=false)`);
    } else if (fs.existsSync(finalPath)) {
      const cur = JSON.parse(fs.readFileSync(finalPath, 'utf8'));
      cur.pendingDeploy = false;
      fs.writeFileSync(finalPath, JSON.stringify(cur, null, 2) + '\n', 'utf8');
    }
    return;
  }

  // Called when Cloudflare deploy fails: saves already-downloaded files & mediaCursor
  // so next run retries deploy WITHOUT re-downloading Firestore docs.
  if (process.argv.includes('--save-progress-on-fail')) {
    const pendingPath = path.join(stateDir, 'pending_sync_state.json');
    const finalPath = path.join(stateDir, 'sync_state.json');
    if (fs.existsSync(pendingPath)) {
      const pending = JSON.parse(fs.readFileSync(pendingPath, 'utf8'));
      const prev = readJsonIfExists(finalPath, { lastSyncAt: null });
      // NEVER advance lastSyncAt when deploy failed!
      pending.lastSyncAt = prev.lastSyncAt || null;
      pending.pendingDeploy = true;
      fs.writeFileSync(finalPath, JSON.stringify(pending, null, 2) + '\n', 'utf8');
      fs.unlinkSync(pendingPath);
      console.log('Saved progress with pendingDeploy=true (lastSyncAt NOT advanced).');
    }
    return;
  }

  const reconcile = process.argv.includes('--reconcile');
  const runStartedAt = new Date();
  const prevState = readJsonIfExists(path.join(stateDir, 'sync_state.json'), {
    lastSyncAt: null,
    lastReconcileAt: null,
    mediaCursor: null,
    mediaCursorSinceAt: null,
    pendingDeploy: false,
    areas: {},
    categories: {},
    shops: {},
    products: {},
    banners: {},
    feed: {},
    dailySpotlight: null,
  });

  // If a previous deploy failed, retry deploying the already-staged dist/ with 0 Firestore reads!
  if (prevState.pendingDeploy === true && !reconcile) {
    console.log('Previous deploy failed (pendingDeploy=true). Retrying Cloudflare upload with 0 Firestore reads.');
    writeGithubOutput('has_changes', 'true');
    writeGithubOutput('est_read_units', '0');
    writeGithubOutput('media_has_more', prevState.mediaCursor ? 'true' : 'false');
    return;
  }

  const sinceDate = prevState.lastSyncAt && !reconcile
    ? new Date(new Date(prevState.lastSyncAt).getTime() - overlapMs)
    : null;

  let firebaseAppMod;
  let firestoreMod;
  try {
    firebaseAppMod = require('firebase-admin/app');
    firestoreMod = require('firebase-admin/firestore');
  } catch {
    console.error('firebase-admin is required. Run inside CI or install firebase-admin.');
    process.exit(1);
  }

  if (!firebaseAppMod.getApps().length) {
    firebaseAppMod.initializeApp({
      credential: firebaseAppMod.applicationDefault(),
    });
  }
  const db = firestoreMod.getFirestore();
  db.settings({ databaseId });

  console.log(
    `Starting CDN publisher (db=${databaseId}, mode=${reconcile ? 'weekly-reconcile' : 'incremental'}, ` +
      `maxReadUnits=${maxReadUnits}, mediaBatchSize=${mediaBatchSize})`,
  );
  if (sinceDate) {
    console.log(`Using overlap window (${overlapMs / 1000}s): since=${sinceDate.toISOString()}`);
  }

  let totalReadUnits = 0;

  // If resuming a multi-batch media backfill, only fetch metadata if we don't have a cursor yet.
  let areasDocs = [];
  let categoriesDocs = [];
  let shopsDocs = [];
  let productsDocs = [];
  let bannersDocs = [];
  let feedDocs = [];
  if (!prevState.mediaCursor || reconcile) {
    const areasRes = await fetchCollectionWithBudget({
      db,
      name: 'areas',
      sinceDate,
      reconcile,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += areasRes.readUnits;
    areasDocs = areasRes.docs;

    const hasCategoriesState = prevState.categories && Object.keys(prevState.categories).length > 0;
    const categoriesSince = hasCategoriesState ? sinceDate : null;
    const categoriesRes = await fetchCollectionWithBudget({
      db,
      name: 'categories',
      sinceDate: categoriesSince,
      reconcile: reconcile || !hasCategoriesState,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += categoriesRes.readUnits;
    categoriesDocs = categoriesRes.docs;

    const shopsRes = await fetchCollectionWithBudget({
      db,
      name: 'shops',
      sinceDate,
      reconcile,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += shopsRes.readUnits;
    shopsDocs = shopsRes.docs;

    const productsRes = await fetchCollectionWithBudget({
      db,
      name: 'products',
      sinceDate,
      reconcile,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += productsRes.readUnits;
    productsDocs = productsRes.docs;

    const bannersRes = await fetchCollectionWithBudget({
      db,
      name: 'banners',
      sinceDate,
      reconcile,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += bannersRes.readUnits;
    bannersDocs = bannersRes.docs;

    const hasFeedState = prevState.feed && Object.keys(prevState.feed).length > 0;
    const feedSince = hasFeedState ? sinceDate : null;
    const feedRes = await fetchCollectionWithBudget({
      db,
      name: 'bazaar_feed',
      sinceDate: feedSince,
      reconcile: reconcile || !hasFeedState,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += feedRes.readUnits;
    feedDocs = feedRes.docs;
  } else {
    console.log(`Resuming batched media sync from cursor=${prevState.mediaCursor.docId} (skipping metadata re-reads).`);
  }

  let mediaDocs = [];
  let mediaCursor = null;
  let mediaComplete = true;
  if (!reconcile) {
    const mediaRes = await fetchMediaBatchWithCursor({
      col: db.collection('media'),
      sinceDate,
      cursor: prevState.mediaCursor,
      batchSize: mediaBatchSize,
      remainingBudget: maxReadUnits - totalReadUnits,
      fieldPathDocumentId: firestoreMod.FieldPath.documentId(),
    });
    totalReadUnits += mediaRes.readUnits;
    mediaDocs = mediaRes.docs;
    mediaCursor = mediaRes.nextCursor;
    mediaComplete = !mediaRes.hasMore;
  } else {
    console.log('[query] media: SKIPPED on weekly reconcile (0 read units; orphan cleanup runs locally).');
  }

  // 1b. Read settings/ui_controls & settings/daily_spotlight (1 read unit each) for CDN-mode customers.
  let uiControlsData = null;
  let uiControlsChangedSince = false;
  if (totalReadUnits < maxReadUnits) {
    try {
      const uiSnap = await db.collection('settings').doc('ui_controls').get();
      totalReadUnits += 1;
      if (uiSnap.exists) {
        uiControlsData = uiSnap.data() || null;
        const updatedMs = uiControlsData?.updatedAt?.toDate
          ? uiControlsData.updatedAt.toDate().getTime()
          : (Date.parse(String(uiControlsData?.updatedAt || '')) || 0);
        uiControlsChangedSince = !sinceDate || updatedMs >= sinceDate.getTime();
      }
    } catch (err) {
      console.warn('[warn] Could not read settings/ui_controls:', err.message);
    }
  }

  let dailySpotlightData = null;
  let spotlightChangedSince = false;
  if (totalReadUnits < maxReadUnits) {
    try {
      const spotSnap = await db.collection('settings').doc('daily_spotlight').get();
      totalReadUnits += 1;
      if (spotSnap.exists) {
        dailySpotlightData = spotSnap.data() || null;
        const updatedMs = dailySpotlightData?.updatedAt?.toDate
          ? dailySpotlightData.updatedAt.toDate().getTime()
          : (Date.parse(String(dailySpotlightData?.updatedAt || '')) || 0);
        spotlightChangedSince = !prevState.dailySpotlight || !sinceDate || updatedMs >= sinceDate.getTime();
      } else if (!prevState.dailySpotlight) {
        dailySpotlightData = {};
        spotlightChangedSince = true;
      }
    } catch (err) {
      console.warn('[warn] Could not read settings/daily_spotlight:', err.message);
    }
  }

  const totalDeltaDocs =
    areasDocs.length + categoriesDocs.length + shopsDocs.length + productsDocs.length + bannersDocs.length + feedDocs.length + mediaDocs.length;
  console.log(
    `Total estimated read units: ${totalReadUnits} / ${maxReadUnits} ` +
      `(deltaDocs=${totalDeltaDocs}, mediaComplete=${mediaComplete}, uiControlsChanged=${uiControlsChangedSince}, spotlightChanged=${spotlightChangedSince})`,
  );

  const existingManifestOnNoDelta = readJsonIfExists(
    path.join(outDir, 'data', 'manifest.json'),
    null,
  );
  const currentContentHashOnNoDelta = computeOutputContentHash(outDir);
  if (
    !reconcile &&
    sinceDate &&
    !prevState.mediaCursor &&
    totalDeltaDocs === 0 &&
    !uiControlsChangedSince &&
    !spotlightChangedSince &&
    existingManifestOnNoDelta?.contentHash === currentContentHashOnNoDelta
  ) {
    console.log('No changes detected since last sync. Skipping build & Cloudflare deploy.');
    writeGithubOutput('has_changes', 'false');
    writeGithubOutput('content_hash', currentContentHashOnNoDelta);
    writeGithubOutput('est_read_units', String(totalReadUnits));
    writeGithubOutput('media_has_more', 'false');
    return;
  }

  const result = applyDeltaAndWriteDist({
    outDir,
    stateDir,
    prevState,
    deltaAreas: areasDocs,
    deltaCategories: categoriesDocs,
    deltaShops: shopsDocs,
    deltaProducts: productsDocs,
    deltaBanners: bannersDocs,
    deltaFeed: feedDocs,
    deltaMedia: mediaDocs,
    dailySpotlight: dailySpotlightData,
    uiControls: uiControlsData,
    reconcile,
    mediaCursor,
    mediaComplete,
    runStartedAtIso: runStartedAt.toISOString(),
  });

  console.log(
    `Build summary: changed=${result.changed}, filesChanged=${result.filesChanged}, ` +
      `orphanedRemoved=${result.orphanedRemoved}, areas=${result.areasCount}, categories=${result.categoriesCount}, ` +
      `shops=${result.shopsCount}, products=${result.productsCount}, banners=${result.bannersCount}, feed=${result.feedCount}, mediaComplete=${result.mediaComplete}`,
  );
  writeGithubOutput('has_changes', result.changed ? 'true' : 'false');
  writeGithubOutput('content_hash', result.contentHash);
  writeGithubOutput('est_read_units', String(totalReadUnits));
  writeGithubOutput('media_has_more', result.mediaComplete ? 'false' : 'true');
}

const isDirectRun = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isDirectRun) {
  runCli().catch((err) => {
    console.error('[publish_cdn ERROR]', err?.stack || err?.message || err);
    process.exit(1);
  });
}
