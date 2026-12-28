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

export const DEFAULT_DATABASE_ID = 'naurangia-bazaar-db';
export const DEFAULT_OVERLAP_MS = 5 * 60 * 1000; // 5 minutes
export const DEFAULT_MAX_READ_UNITS = 20000;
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
  };
}

/**
 * Strict public-only shop serializer (NO sellerUid, email, verificationDocs, upiId/upiQrUrl).
 */
export function serializePublicShop(docId, data = {}) {
  const shopId = String(data.shopId || docId || '').trim();
  if (!isSafeId(shopId)) return null;
  if (data.isDeleted === true || data.isActive !== true || data.isApproved !== true) {
    return null;
  }
  const photoMediaId = isSafeId(data.photoMediaId) ? data.photoMediaId : null;
  const posterMediaId = isSafeId(data.posterMediaId) ? data.posterMediaId : null;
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
export function serializePublicProduct(docId, data = {}) {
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

  const photoMediaId = isSafeId(data.photoMediaId) ? data.photoMediaId : null;
  const imageUrl = typeof data.imageUrl === 'string' && data.imageUrl.startsWith('https://')
    ? data.imageUrl.trim()
    : '';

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
    photoUrl: photoMediaId ? `/images/full/${photoMediaId}.jpg` : imageUrl,
    thumbUrl: photoMediaId ? `/images/thumb/${photoMediaId}.jpg` : imageUrl,
    photoMediaId,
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

export function collectActiveMediaIds(shopsMap, productsMap) {
  const active = new Set();
  const extractFromUrl = (url) => {
    if (typeof url !== 'string') return;
    const m = /^\/images\/(?:full|thumb)\/([A-Za-z0-9_-]{1,128})\.jpg$/.exec(url);
    if (m) active.add(m[1]);
  };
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
  deltaShops = [],
  deltaProducts = [],
  deltaMedia = [],
  reconcile = false,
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
  const shopsMap = reconcile ? {} : { ...(prevState.shops || {}) };
  const productsMap = reconcile ? {} : { ...(prevState.products || {}) };

  // 1. Apply areas delta.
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

  // 2. Apply shops delta.
  for (const rec of deltaShops) {
    const id = rec.data?.shopId || rec.id;
    if (!isSafeId(id)) continue;
    const pub = serializePublicShop(id, rec.data);
    if (pub) {
      shopsMap[id] = pub;
    } else {
      delete shopsMap[id];
    }
  }

  // 3. Apply products delta.
  for (const rec of deltaProducts) {
    const id = rec.data?.productId || rec.id;
    if (!isSafeId(id)) continue;
    const pub = serializePublicProduct(id, rec.data);
    if (pub) {
      productsMap[id] = pub;
    } else {
      delete productsMap[id];
    }
  }

  let filesChanged = 0;

  // 4. Apply media delta (skipped on weekly reconcile — ZERO media blob reads!).
  if (!reconcile) {
    for (const rec of deltaMedia) {
      const id = rec.data?.mediaId || rec.id;
      if (!isSafeId(id)) continue;
      const fullPath = path.join(fullImgDir, `${id}.jpg`);
      const thumbPath = path.join(thumbImgDir, `${id}.jpg`);
      if (rec.data?.isDeleted === true) {
        if (removeFileIfExists(fullPath)) filesChanged += 1;
        if (removeFileIfExists(thumbPath)) filesChanged += 1;
        continue;
      }
      const fullBuf = parseJpegDataUri(rec.data?.fullDataUri);
      const thumbBuf = parseJpegDataUri(rec.data?.thumbDataUri);
      if (fullBuf && fullBuf.length <= 100 * 1024) {
        if (writeFileIfChanged(fullPath, fullBuf)) filesChanged += 1;
      }
      if (thumbBuf && thumbBuf.length <= 10 * 1024) {
        if (writeFileIfChanged(thumbPath, thumbBuf)) filesChanged += 1;
      }
    }
  }

  // 5. Remove products belonging to shops that are no longer active/approved.
  for (const [productId, prod] of Object.entries(productsMap)) {
    if (!shopsMap[prod.shopId]) {
      delete productsMap[productId];
    }
  }

  // 6. On weekly reconcile, delete orphaned image files without downloading media docs!
  let orphanedRemoved = 0;
  if (reconcile) {
    const activeMedia = collectActiveMediaIds(shopsMap, productsMap);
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
  }

  // 7. Write areas_list.json.
  const sortedAreas = Object.values(areasMap).sort(
    (a, b) => a.sortOrder - b.sortOrder || a.nameEn.localeCompare(b.nameEn),
  );
  if (writeJsonIfChanged(path.join(dataDir, 'areas_list.json'), { areas: sortedAreas })) {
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

  // 10. Write manifest.json ONLY if content files changed.
  const contentHash = crypto
    .createHash('sha256')
    .update(JSON.stringify({ areas: sortedAreas, shops: Object.keys(shopsMap).sort(), products: Object.keys(productsMap).sort() }))
    .update(String(filesChanged))
    .digest('hex')
    .slice(0, 12);

  if (filesChanged > 0 || !fs.existsSync(path.join(dataDir, 'manifest.json'))) {
    writeJsonIfChanged(path.join(dataDir, 'manifest.json'), {
      version: contentHash,
      publishedAt: runStartedAtIso,
      areasCount: sortedAreas.length,
      shopsCount: Object.keys(shopsMap).length,
      productsCount: Object.keys(productsMap).length,
    });
    if (filesChanged === 0) filesChanged = 1;
  }

  // Two-phase state: write PENDING state; promote only AFTER Cloudflare deploy succeeds!
  const nextState = {
    lastSyncAt: runStartedAtIso,
    lastReconcileAt: reconcile ? runStartedAtIso : (prevState.lastReconcileAt || null),
    areas: areasMap,
    shops: shopsMap,
    products: productsMap,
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
    areasCount: sortedAreas.length,
    shopsCount: Object.keys(shopsMap).length,
    productsCount: Object.keys(productsMap).length,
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
        `Aborting BEFORE writing/deploying and keeping lastSyncAt unchanged.`,
    );
  }
  return { docs, readUnits };
}

async function runCli() {
  const outDir = path.resolve(process.env.CDN_OUT_DIR || 'cdn-dist');
  const stateDir = path.resolve(process.env.CDN_STATE_DIR || 'cdn-state-meta');
  const databaseId = process.env.FIRESTORE_DATABASE_ID || DEFAULT_DATABASE_ID;
  const maxReadUnits = Number(process.env.MAX_READ_UNITS_PER_RUN || DEFAULT_MAX_READ_UNITS);
  const overlapMs = Number(process.env.SYNC_OVERLAP_MS || DEFAULT_OVERLAP_MS);

  const commitStateOnly = process.argv.includes('--commit-state');
  if (commitStateOnly) {
    const pendingPath = path.join(stateDir, 'pending_sync_state.json');
    const finalPath = path.join(stateDir, 'sync_state.json');
    if (!fs.existsSync(pendingPath)) {
      console.log('No pending_sync_state.json found; nothing to commit.');
      return;
    }
    fs.copyFileSync(pendingPath, finalPath);
    fs.unlinkSync(pendingPath);
    console.log(`Promoted pending_sync_state.json -> ${finalPath}`);
    return;
  }

  const reconcile = process.argv.includes('--reconcile');
  const runStartedAt = new Date();
  const prevState = readJsonIfExists(path.join(stateDir, 'sync_state.json'), {
    lastSyncAt: null,
    lastReconcileAt: null,
    areas: {},
    shops: {},
    products: {},
  });

  const sinceDate = prevState.lastSyncAt && !reconcile
    ? new Date(new Date(prevState.lastSyncAt).getTime() - overlapMs)
    : null;

  let admin;
  try {
    admin = require('firebase-admin');
  } catch {
    console.error('firebase-admin is required. Run inside CI or install firebase-admin.');
    process.exit(1);
  }

  if (!admin.apps.length) {
    admin.initializeApp();
  }
  const db = admin.firestore();
  db.settings({ databaseId });

  console.log(`Starting CDN publisher (db=${databaseId}, mode=${reconcile ? 'weekly-reconcile' : 'incremental'}, maxReadUnits=${maxReadUnits})`);
  if (sinceDate) {
    console.log(`Using overlap window (${overlapMs / 1000}s): since=${sinceDate.toISOString()}`);
  }

  let totalReadUnits = 0;

  const areasRes = await fetchCollectionWithBudget({
    db,
    name: 'areas',
    sinceDate,
    reconcile,
    remainingBudget: maxReadUnits - totalReadUnits,
  });
  totalReadUnits += areasRes.readUnits;

  const shopsRes = await fetchCollectionWithBudget({
    db,
    name: 'shops',
    sinceDate,
    reconcile,
    remainingBudget: maxReadUnits - totalReadUnits,
  });
  totalReadUnits += shopsRes.readUnits;

  const productsRes = await fetchCollectionWithBudget({
    db,
    name: 'products',
    sinceDate,
    reconcile,
    remainingBudget: maxReadUnits - totalReadUnits,
  });
  totalReadUnits += productsRes.readUnits;

  // Weekly reconcile intentionally SKIPS `media` blob reads to stay far under 20,000 read units!
  let mediaDocs = [];
  if (!reconcile) {
    const mediaRes = await fetchCollectionWithBudget({
      db,
      name: 'media',
      sinceDate,
      reconcile: false,
      remainingBudget: maxReadUnits - totalReadUnits,
    });
    totalReadUnits += mediaRes.readUnits;
    mediaDocs = mediaRes.docs;
  } else {
    console.log('[query] media: SKIPPED on weekly reconcile (0 read units; orphan cleanup runs locally).');
  }

  const totalDeltaDocs = areasRes.docs.length + shopsRes.docs.length + productsRes.docs.length + mediaDocs.length;
  console.log(`Total estimated read units: ${totalReadUnits} / ${maxReadUnits} (deltaDocs=${totalDeltaDocs})`);

  if (!reconcile && sinceDate && totalDeltaDocs === 0) {
    console.log('No changes detected since last sync. Skipping build & Cloudflare deploy.');
    writeGithubOutput('has_changes', 'false');
    writeGithubOutput('est_read_units', String(totalReadUnits));
    return;
  }

  const result = applyDeltaAndWriteDist({
    outDir,
    stateDir,
    prevState,
    deltaAreas: areasRes.docs,
    deltaShops: shopsRes.docs,
    deltaProducts: productsRes.docs,
    deltaMedia: mediaDocs,
    reconcile,
    runStartedAtIso: runStartedAt.toISOString(),
  });

  console.log(
    `Build summary: changed=${result.changed}, filesChanged=${result.filesChanged}, ` +
      `orphanedRemoved=${result.orphanedRemoved}, areas=${result.areasCount}, ` +
      `shops=${result.shopsCount}, products=${result.productsCount}`,
  );
  writeGithubOutput('has_changes', result.changed ? 'true' : 'false');
  writeGithubOutput('est_read_units', String(totalReadUnits));
}

const isDirectRun = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isDirectRun) {
  runCli().catch((err) => {
    console.error('[publish_cdn ERROR]', err.message);
    process.exit(1);
  });
}
