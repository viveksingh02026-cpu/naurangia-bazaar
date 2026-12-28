#!/usr/bin/env node
/**
 * Non-destructive migration: copies legacy base64 data URIs from `shops` and
 * `products` into separate `media/{mediaId}` documents (full <= 100 KB,
 * thumb <= 10 KB).
 *
 * SAFETY GUARANTEES:
 * - Dry-run by default (NO writes unless `--apply` is passed).
 * - NEVER deletes or modifies existing `shops` or `products` fields/docs.
 * - Uses deterministic `mediaId` so re-running is idempotent.
 * - Never embeds credentials; uses `GOOGLE_APPLICATION_CREDENTIALS` or ADC.
 *
 * Usage:
 *   node scripts/migrate_media.mjs              # dry-run report only
 *   node scripts/migrate_media.mjs --apply      # copy into media/{mediaId}
 */

import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const MAX_FULL_BYTES = 100 * 1024;
const MAX_THUMB_BYTES = 10 * 1024;
const MAX_FULL_DATA_URI_LEN = 136600;
const MAX_THUMB_DATA_URI_LEN = 13700;
const DATABASE_ID = process.env.FIRESTORE_DATABASE_ID || '(default)';
const APPLY = process.argv.includes('--apply');

const DATA_URI_RE = /^data:image\/(jpeg|jpg|png|webp);base64,([A-Za-z0-9+/=]+)$/;

function parseDataUri(uri) {
  if (typeof uri !== 'string') return null;
  const trimmed = uri.trim();
  const match = DATA_URI_RE.exec(trimmed);
  if (!match) return null;
  return {
    mime: match[1] === 'jpg' ? 'jpeg' : match[1],
    buffer: Buffer.from(match[2], 'base64'),
    originalLen: trimmed.length,
  };
}

function toDataUri(buffer) {
  return `data:image/jpeg;base64,${buffer.toString('base64')}`;
}

async function loadSharpOrNull() {
  try {
    const mod = await import('sharp');
    return mod.default || mod;
  } catch {
    return null;
  }
}

async function compressToLimit(sharpFn, inputBuffer, maxDimension, maxBytes, qualitySteps) {
  let dim = maxDimension;
  for (let attempt = 0; attempt < 5; attempt++) {
    for (const quality of qualitySteps) {
      const out = await sharpFn(inputBuffer)
        .rotate()
        .resize({ width: dim, height: dim, fit: 'inside', withoutEnlargement: true })
        .jpeg({ quality, mozjpeg: true })
        .toBuffer();
      if (out.length <= maxBytes) {
        return out;
      }
    }
    dim = Math.max(64, Math.round(dim * 0.78));
  }
  throw new Error(`Could not compress image under ${maxBytes} bytes`);
}

function safeId(raw) {
  return String(raw || '')
    .trim()
    .replace(/[^a-zA-Z0-9_-]/g, '_')
    .slice(0, 110);
}

async function main() {
  let admin;
  try {
    admin = require('firebase-admin');
  } catch {
    console.error('firebase-admin not found. Run from a directory with firebase-admin installed.');
    process.exit(1);
  }

  const sharpFn = await loadSharpOrNull();
  if (!sharpFn && APPLY) {
    console.error('sharp is required for --apply compression (full <= 100 KB, thumb <= 10 KB).');
    console.error('Install with: npm install --no-save sharp');
    process.exit(1);
  }

  if (!admin.apps.length) {
    admin.initializeApp();
  }

  const db = admin.firestore();
  db.settings({ databaseId: DATABASE_ID });

  const candidates = [];

  const shopsSnap = await db.collection('shops').get();
  for (const docSnap of shopsSnap.docs) {
    const data = docSnap.data() || {};
    const shopId = data.shopId || docSnap.id;
    const logo = parseDataUri(data.imageUrl);
    if (logo) {
      candidates.push({
        mediaId: `shop_${safeId(shopId)}_logo`,
        shopId,
        targetType: 'shop_logo',
        targetId: shopId,
        source: logo,
      });
    }
    const poster = parseDataUri(data.posterUrl);
    if (poster) {
      candidates.push({
        mediaId: `shop_${safeId(shopId)}_poster`,
        shopId,
        targetType: 'shop_poster',
        targetId: shopId,
        source: poster,
      });
    }
  }

  const productsSnap = await db.collection('products').get();
  for (const docSnap of productsSnap.docs) {
    const data = docSnap.data() || {};
    const productId = data.productId || docSnap.id;
    const shopId = data.shopId || '';
    if (!shopId) continue;

    const seen = new Set();
    const urls = [];
    if (typeof data.imageUrl === 'string' && data.imageUrl.trim()) {
      urls.push(data.imageUrl.trim());
    }
    if (Array.isArray(data.imageUrls)) {
      for (const u of data.imageUrls) {
        if (typeof u === 'string' && u.trim()) urls.push(u.trim());
      }
    }

    let idx = 0;
    for (const u of urls) {
      if (seen.has(u)) continue;
      seen.add(u);
      const parsed = parseDataUri(u);
      if (!parsed) continue;
      candidates.push({
        mediaId: `prod_${safeId(productId)}_${idx}`,
        shopId,
        targetType: 'product_photo',
        targetId: productId,
        source: parsed,
      });
      idx += 1;
    }
  }

  const bannersSnap = await db.collection('banners').get();
  for (const docSnap of bannersSnap.docs) {
    const data = docSnap.data() || {};
    const bannerId = data.bannerId || docSnap.id;
    const parsed = parseDataUri(data.imageUrl);
    if (!parsed) continue;
    candidates.push({
      mediaId: `banner_${safeId(bannerId)}_0`,
      shopId: '__admin__',
      targetType: 'banner',
      targetId: bannerId,
      source: parsed,
    });
  }

  console.log(`Database: ${DATABASE_ID}`);
  console.log(`Mode: ${APPLY ? 'APPLY (copying to media/, NOT deleting legacy data)' : 'DRY-RUN (read-only)'}`);
  console.log(`Scanned shops: ${shopsSnap.size}, products: ${productsSnap.size}, banners: ${bannersSnap.size}`);
  console.log(`Base64 media candidates found: ${candidates.length}`);

  let migrated = 0;
  let skippedExisting = 0;
  let failed = 0;

  for (const item of candidates) {
    if (!APPLY) {
      const kb = (item.source.buffer.length / 1024).toFixed(1);
      console.log(`  [dry-run] ${item.mediaId} (${item.targetType}, shop=${item.shopId}, src=${kb} KB)`);
      continue;
    }

    try {
      const ref = db.collection('media').doc(item.mediaId);
      const existing = await ref.get();
      if (existing.exists) {
        skippedExisting += 1;
        continue;
      }

      const fullBuf = await compressToLimit(
        sharpFn,
        item.source.buffer,
        960,
        MAX_FULL_BYTES,
        [82, 70, 58, 46, 36, 28],
      );
      const thumbBuf = await compressToLimit(
        sharpFn,
        item.source.buffer,
        220,
        MAX_THUMB_BYTES,
        [78, 66, 54, 42, 32, 24],
      );

      const fullDataUri = toDataUri(fullBuf);
      const thumbDataUri = toDataUri(thumbBuf);
      if (fullDataUri.length > MAX_FULL_DATA_URI_LEN || thumbDataUri.length > MAX_THUMB_DATA_URI_LEN) {
        throw new Error('Encoded data URI exceeded media rule limit');
      }

      await ref.set({
        mediaId: item.mediaId,
        shopId: item.shopId,
        targetType: item.targetType,
        targetId: item.targetId,
        fullDataUri,
        thumbDataUri,
        fullBytes: fullBuf.length,
        thumbBytes: thumbBuf.length,
        mimeType: 'image/jpeg',
        isDeleted: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      migrated += 1;
      console.log(
        `  [migrated] ${item.mediaId} (full=${(fullBuf.length / 1024).toFixed(1)} KB, thumb=${(thumbBuf.length / 1024).toFixed(1)} KB)`,
      );
    } catch (err) {
      failed += 1;
      console.error(`  [failed] ${item.mediaId}: ${err.message}`);
    }
  }

  console.log(
    `Summary: candidates=${candidates.length}, migrated=${migrated}, skippedExisting=${skippedExisting}, failed=${failed}`,
  );
  if (failed > 0) process.exit(1);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
