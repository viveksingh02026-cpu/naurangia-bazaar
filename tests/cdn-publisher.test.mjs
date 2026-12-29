import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import {
  applyDeltaAndWriteDist,
  computeOutputContentHash,
  estimateDocReadUnits,
  fetchMediaBatchWithCursor,
  serializePublicProduct,
  serializePublicShop,
  stripVolatileTimestamps,
} from '../scripts/publish_cdn.mjs';

test('estimateDocReadUnits bills in 4 KiB Enterprise tranches (150 KB media doc ~= 38 units)', () => {
  const smallDoc = { shopId: 's1', name: 'Sharma Kirana' };
  assert.equal(estimateDocReadUnits(smallDoc), 1);

  const maxMediaDoc = {
    mediaId: 'prod_p1_0',
    fullDataUri: 'data:image/jpeg;base64,' + 'A'.repeat(136536),
    thumbDataUri: 'data:image/jpeg;base64,' + 'B'.repeat(13656),
    fullBytes: 102400,
    thumbBytes: 10240,
  };
  const units = estimateDocReadUnits(maxMediaDoc);
  assert.ok(units >= 37 && units <= 38, `Expected 37-38 read units, got ${units}`);
});

test('public serializers strip all private/seller/verification fields', () => {
  const shop = serializePublicShop('shopA', {
    shopId: 'shopA',
    areaId: 'naurangia',
    areaName: 'Naurangia',
    name: 'Sharma Kirana',
    address: 'Main Chauraha',
    phone: '9876543210',
    whatsapp: '9876543210',
    isApproved: true,
    isActive: true,
    sellerUid: 'SECRET_UID',
    email: 'secret@example.com',
    verificationDocs: ['data:image/jpeg;base64,SECRET'],
    upiId: 'secret@upi',
    upiQrUrl: 'data:image/jpeg;base64,SECRETQR',
    photoMediaId: 'shop_a_logo',
  });
  assert.ok(shop);
  assert.equal('sellerUid' in shop, false);
  assert.equal('email' in shop, false);
  assert.equal('verificationDocs' in shop, false);
  assert.equal('upiId' in shop, false);
  assert.equal('upiQrUrl' in shop, false);
  assert.equal(shop.photoUrl, '/images/full/shop_a_logo.jpg');
  assert.equal(shop.thumbUrl, '/images/thumb/shop_a_logo.jpg');

  const prod = serializePublicProduct('p1', {
    productId: 'p1',
    shopId: 'shopA',
    name: 'Mustard Oil',
    price: 145,
    mrp: 165,
    isActive: true,
    isModeratedBlocked: false,
    approvalStatus: 'approved',
    approvalNote: 'INTERNAL_NOTE',
    aiSourceJobId: 'job123',
    photoMediaId: 'prod_p1_0',
  });
  assert.ok(prod);
  assert.equal('approvalNote' in prod, false);
  assert.equal('aiSourceJobId' in prod, false);
  assert.equal(prod.thumbUrl, '/images/thumb/prod_p1_0.jpg');
});

test('incremental sync writes JSON/images, soft-deletes remove files, and reconcile cleans orphans', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-cdn-test-'));
  const outDir = path.join(tmp, 'dist');
  const stateDir = path.join(tmp, 'state');

  const fakeFull = 'data:image/jpeg;base64,' + Buffer.from('FULLJPEG').toString('base64');
  const fakeThumb = 'data:image/jpeg;base64,' + Buffer.from('THMB').toString('base64');

  // Run 1: initial incremental publish.
  const r1 = applyDeltaAndWriteDist({
    outDir,
    stateDir,
    prevState: { lastSyncAt: null, areas: {}, shops: {}, products: {} },
    deltaAreas: [{ id: 'naurangia', data: { areaId: 'naurangia', nameEn: 'Naurangia', nameHi: 'नौरंगिया', isActive: true, sortOrder: 1 } }],
    deltaShops: [{ id: 'shopA', data: { shopId: 'shopA', areaId: 'naurangia', name: 'Shop A', isApproved: true, isActive: true, photoMediaId: 'm_shop_a' } }],
    deltaProducts: [{ id: 'p1', data: { productId: 'p1', shopId: 'shopA', name: 'Sugar', price: 45, mrp: 50, isActive: true, isModeratedBlocked: false, approvalStatus: 'approved', photoMediaId: 'm_prod_1' } }],
    deltaMedia: [
      { id: 'm_shop_a', data: { mediaId: 'm_shop_a', fullDataUri: fakeFull, thumbDataUri: fakeThumb, isDeleted: false } },
      { id: 'm_prod_1', data: { mediaId: 'm_prod_1', fullDataUri: fakeFull, thumbDataUri: fakeThumb, isDeleted: false } },
      { id: 'm_orphan', data: { mediaId: 'm_orphan', fullDataUri: fakeFull, thumbDataUri: fakeThumb, isDeleted: false } },
    ],
    runStartedAtIso: '2026-12-28T03:00:00.000Z',
  });
  assert.equal(r1.changed, true);
  assert.equal(r1.productsCount, 1);
  assert.ok(fs.existsSync(path.join(outDir, 'data/areas_list.json')));
  assert.ok(fs.existsSync(path.join(outDir, 'data/areas/naurangia.json')));
  assert.ok(fs.existsSync(path.join(outDir, 'data/catalogs/shopA.json')));
  assert.ok(fs.existsSync(path.join(outDir, 'images/full/m_prod_1.jpg')));
  assert.ok(fs.existsSync(path.join(outDir, 'images/thumb/m_orphan.jpg')));

  // Two-phase guarantee: pending state written, sync_state.json NOT promoted yet!
  assert.ok(fs.existsSync(path.join(stateDir, 'pending_sync_state.json')));
  assert.equal(fs.existsSync(path.join(stateDir, 'sync_state.json')), false);

  // Run 2a: default reconcile (ENABLE_ORPHAN_PRUNE unset) MUST NOT wipe images in Phase 1.
  const r2Safe = applyDeltaAndWriteDist({
    outDir,
    stateDir,
    prevState: r1.nextState,
    deltaAreas: [{ id: 'naurangia', data: { areaId: 'naurangia', nameEn: 'Naurangia', isActive: true, sortOrder: 1 } }],
    deltaShops: [{ id: 'shopA', data: { shopId: 'shopA', areaId: 'naurangia', name: 'Shop A', isApproved: true, isActive: true, photoMediaId: 'm_shop_a' } }],
    deltaProducts: [],
    reconcile: true,
    runStartedAtIso: '2026-12-28T05:00:00.000Z',
  });
  assert.equal(r2Safe.orphanedRemoved, 0);
  assert.ok(fs.existsSync(path.join(outDir, 'images/full/m_orphan.jpg')));

  // Run 2b: weekly reconcile WITH ENABLE_ORPHAN_PRUNE=true removes orphaned files without media reads.
  process.env.ENABLE_ORPHAN_PRUNE = 'true';
  const r2 = applyDeltaAndWriteDist({
    outDir,
    stateDir,
    prevState: r1.nextState,
    deltaAreas: [{ id: 'naurangia', data: { areaId: 'naurangia', nameEn: 'Naurangia', isActive: true, sortOrder: 1 } }],
    deltaShops: [{ id: 'shopA', data: { shopId: 'shopA', areaId: 'naurangia', name: 'Shop A', isApproved: true, isActive: true, photoMediaId: 'm_shop_a' } }],
    deltaProducts: [], // p1 removed/deactivated
    reconcile: true,
    runStartedAtIso: '2026-12-28T06:00:00.000Z',
  });
  delete process.env.ENABLE_ORPHAN_PRUNE;
  assert.equal(r2.productsCount, 0);
  // m_orphan (2 files) + m_prod_1 (2 files) cleaned up with ZERO media reads!
  assert.equal(r2.orphanedRemoved, 4);
  assert.equal(fs.existsSync(path.join(outDir, 'images/full/m_orphan.jpg')), false);
  assert.equal(fs.existsSync(path.join(outDir, 'images/full/m_prod_1.jpg')), false);
  assert.ok(fs.existsSync(path.join(outDir, 'images/full/m_shop_a.jpg')));

  // Clean temp dir.
  fs.rmSync(tmp, { recursive: true, force: true });
});

test('600-photo initial publish completes cleanly in resumable batches of 200 under 20,000 read units/run', async () => {
  const baseMs = Date.parse('2026-12-20T00:00:00.000Z');
  const fullPayload = 'data:image/jpeg;base64,' + 'A'.repeat(136536);
  const thumbPayload = 'data:image/jpeg;base64,' + 'B'.repeat(13656);

  // Build 600 realistic ~147 KiB (37-38 read units each) media documents.
  const allDocs = Array.from({ length: 600 }, (_, idx) => ({
    id: `m_${String(idx).padStart(4, '0')}`,
    data: () => ({
      mediaId: `m_${String(idx).padStart(4, '0')}`,
      fullDataUri: fullPayload,
      thumbDataUri: thumbPayload,
      fullBytes: 102400,
      thumbBytes: 10240,
      isDeleted: false,
      updatedAt: new Date(baseMs + idx * 1000),
    }),
  }));

  // Minimal in-memory Firestore query mock supporting orderBy/startAfter/limit/get.
  function makeMockCol(docs) {
    const buildQuery = (cursorDate = null, cursorId = null, maxN = Infinity) => ({
      where() { return buildQuery(cursorDate, cursorId, maxN); },
      orderBy() { return buildQuery(cursorDate, cursorId, maxN); },
      startAfter(d, id = null) { return buildQuery(d, id, maxN); },
      limit(n) { return buildQuery(cursorDate, cursorId, n); },
      async get() {
        let startIdx = 0;
        if (cursorDate) {
          startIdx = docs.findIndex((item) => {
            const t = item.data().updatedAt.getTime();
            const ct = cursorDate.getTime();
            if (t > ct) return true;
            if (t === ct && cursorId && item.id > cursorId) return true;
            return false;
          });
          if (startIdx === -1) return { empty: true, docs: [] };
        }
        const slice = docs.slice(startIdx, startIdx + maxN);
        return { empty: slice.length === 0, docs: slice };
      },
    });
    return buildQuery();
  }

  const col = makeMockCol(allDocs);
  const collectedIds = new Set();
  let cursor = null;
  let runs = 0;

  while (runs < 10) {
    runs += 1;
    const res = await fetchMediaBatchWithCursor({
      col,
      sinceDate: null,
      cursor,
      batchSize: 200,
      remainingBudget: 20000,
      fieldPathDocumentId: '__name__',
    });
    // Every single run MUST stay strictly under the 20,000 Enterprise read-unit cap!
    assert.ok(res.readUnits <= 20000, `Run ${runs} exceeded cap: ${res.readUnits}`);
    assert.ok(res.docs.length <= 200);
    if (res.hasMore) {
      assert.ok(res.docs.length > 0);
    }
    for (const d of res.docs) collectedIds.add(d.id);
    cursor = res.nextCursor;
    if (!res.hasMore) break;
  }

  assert.equal(collectedIds.size, 600);
  // Runs should be 3–4 (3 × 200 = 600; 1 final empty check if exact multiple of 200).
  assert.ok(runs >= 3 && runs <= 4, `Expected 3-4 runs, took ${runs}`);

  // Verify deploy failure leaves lastSyncAt unchanged while preserving mediaCursor & pendingDeploy.
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-cdn-600-'));
  const outDir = path.join(tmp, 'dist');
  const stateDir = path.join(tmp, 'state');
  const r = applyDeltaAndWriteDist({
    outDir,
    stateDir,
    prevState: { lastSyncAt: null, areas: {}, shops: {}, products: {} },
    mediaCursor: { docId: 'm_0199', updatedAtIso: new Date(baseMs + 199000).toISOString() },
    mediaComplete: false,
    runStartedAtIso: '2026-12-28T04:00:00.000Z',
  });
  assert.equal(r.nextState.lastSyncAt, null);
  assert.equal(r.nextState.mediaCursor.docId, 'm_0199');
  assert.equal(r.nextState.pendingDeploy, true);
  fs.rmSync(tmp, { recursive: true, force: true });
});

test('publishes banners.json with banner images and infers deterministic mediaIds without photoMediaId field', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-cdn-banners-'));
  try {
    const outDir = path.join(tmp, 'dist');
    const stateDir = path.join(tmp, 'state');
    const fakeFull = 'data:image/jpeg;base64,' + Buffer.from('FULLJPEG').toString('base64');
    const fakeThumb = 'data:image/jpeg;base64,' + Buffer.from('THMB').toString('base64');

    const res = applyDeltaAndWriteDist({
      outDir,
      stateDir,
      prevState: { lastSyncAt: null, areas: {}, shops: {}, products: {}, banners: {} },
      deltaAreas: [
        { id: 'naurangia', data: { areaId: 'naurangia', nameEn: 'Naurangia', isActive: true, sortOrder: 1 } },
      ],
      deltaShops: [
        // No photoMediaId field stored on shop doc — inferred via deterministic shop_<id>_logo!
        { id: 'shop_1', data: { shopId: 'shop_1', areaId: 'naurangia', name: 'Verma Kirana', isApproved: true, isActive: true } },
      ],
      deltaProducts: [
        // No photoMediaId field stored on product doc — inferred via deterministic prod_<id>_0!
        { id: 'prod_1', data: { productId: 'prod_1', shopId: 'shop_1', name: 'Sugar', price: 45, isActive: true, isModeratedBlocked: false, approvalStatus: 'approved' } },
      ],
      deltaBanners: [
        { id: 'ban_1', data: { bannerId: 'ban_1', title: 'Diwali Sale', badgeText: 'NEW', targetType: 'shop', targetId: 'shop_1', sortOrder: 1, isActive: true } },
        { id: 'ban_off', data: { bannerId: 'ban_off', title: 'Hidden', isActive: false } },
      ],
      deltaMedia: [
        { id: 'shop_shop_1_logo', data: { mediaId: 'shop_shop_1_logo', fullDataUri: fakeFull, thumbDataUri: fakeThumb, isDeleted: false } },
        { id: 'prod_prod_1_0', data: { mediaId: 'prod_prod_1_0', fullDataUri: fakeFull, thumbDataUri: fakeThumb, isDeleted: false } },
        { id: 'banner_ban_1_0', data: { mediaId: 'banner_ban_1_0', fullDataUri: fakeFull, thumbDataUri: fakeThumb, isDeleted: false } },
      ],
      runStartedAtIso: '2026-12-28T11:00:00.000Z',
    });

    assert.equal(res.bannersCount, 1);
    const bannersJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/banners.json'), 'utf8'));
    assert.equal(bannersJson.banners.length, 1);
    assert.equal(bannersJson.banners[0].bannerId, 'ban_1');
    assert.equal(bannersJson.banners[0].imageUrl, '/images/full/banner_ban_1_0.jpg');
    assert.equal(bannersJson.banners[0].thumbUrl, '/images/thumb/banner_ban_1_0.jpg');

    const areaShops = JSON.parse(fs.readFileSync(path.join(outDir, 'data/areas/naurangia.json'), 'utf8'));
    assert.equal(areaShops.shops[0].thumbUrl, '/images/thumb/shop_shop_1_logo.jpg');
    const catalog = JSON.parse(fs.readFileSync(path.join(outDir, 'data/catalogs/shop_1.json'), 'utf8'));
    assert.equal(catalog.products[0].thumbUrl, '/images/thumb/prod_prod_1_0.jpg');

    assert.equal(fs.existsSync(path.join(outDir, 'images/full/banner_ban_1_0.jpg')), true);
    assert.equal(fs.existsSync(path.join(outDir, 'images/thumb/banner_ban_1_0.jpg')), true);
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

test('publishes ui_controls.json, area overrides, banner areaId, and excludes paused shops', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-cdn-uictrl-'));
  try {
    const outDir = path.join(tmp, 'dist');
    const stateDir = path.join(tmp, 'state');

    const res = applyDeltaAndWriteDist({
      outDir,
      stateDir,
      prevState: { lastSyncAt: null, areas: {}, shops: {}, products: {}, banners: {} },
      deltaAreas: [
        {
          id: 'naurangia',
          data: {
            areaId: 'naurangia',
            nameEn: 'Naurangia',
            isActive: true,
            sortOrder: 1,
            bannerEnabled: false,
            deliveryEnabled: true,
            ordersEnabled: false,
            customNotice: 'Evening rain delay',
          },
        },
      ],
      deltaShops: [
        { id: 'shop_live', data: { shopId: 'shop_live', areaId: 'naurangia', name: 'Live Shop', isApproved: true, isActive: true, storefrontPaused: false } },
        { id: 'shop_paused', data: { shopId: 'shop_paused', areaId: 'naurangia', name: 'Paused Shop', isApproved: true, isActive: true, storefrontPaused: true } },
      ],
      deltaBanners: [
        { id: 'ban_area', data: { bannerId: 'ban_area', areaId: 'naurangia', title: 'Local Offer', isActive: true, sortOrder: 1 } },
      ],
      uiControls: {
        configVersion: 4,
        updatedByUid: 'admin-1',
        updatedAt: '2026-12-28T14:00:00.000Z',
        global: { maintenanceModeTarget: 'customers', googleSignInEnabled: false },
        customer: { showPriceComparison: false },
        seller: { autoApproveProducts: true },
        overrides: { frozenShopIds: ['shop_frozen'] },
      },
      runStartedAtIso: '2026-12-28T14:05:00.000Z',
    });

    assert.equal(res.changed, true);
    assert.equal(res.shopsCount, 1);

    const uiControlsJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/ui_controls.json'), 'utf8'));
    assert.equal(uiControlsJson.configVersion, 4);
    assert.equal(uiControlsJson.global.maintenanceModeTarget, 'customers');
    assert.equal(uiControlsJson.customer.showPriceComparison, false);
    assert.equal(uiControlsJson.seller.autoApproveProducts, true);

    const areasJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/areas_list.json'), 'utf8'));
    assert.equal(areasJson.areas[0].bannerEnabled, false);
    assert.equal(areasJson.areas[0].ordersEnabled, false);
    assert.equal(areasJson.areas[0].customNotice, 'Evening rain delay');

    const bannersJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/banners.json'), 'utf8'));
    assert.equal(bannersJson.banners[0].areaId, 'naurangia');

    const areaShops = JSON.parse(fs.readFileSync(path.join(outDir, 'data/areas/naurangia.json'), 'utf8'));
    assert.equal(areaShops.shops.length, 1);
    assert.equal(areaShops.shops[0].shopId, 'shop_live');
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

test('publishes categories.json, materializes inline JPEG fallback when media doc missing, and clears soft-deleted image refs', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-cdn-cat-fallback-'));
  try {
    const outDir = path.join(tmp, 'dist');
    const stateDir = path.join(tmp, 'state');
    const inlineProdJpeg = 'data:image/jpeg;base64,' + Buffer.from('INLINEPRODJPEG').toString('base64');
    const bannerFull = 'data:image/jpeg;base64,' + Buffer.from('BANNERFULL').toString('base64');
    const bannerThumb = 'data:image/jpeg;base64,' + Buffer.from('BANNERTHUMB').toString('base64');

    const r1 = applyDeltaAndWriteDist({
      outDir,
      stateDir,
      prevState: { lastSyncAt: null, areas: {}, categories: {}, shops: {}, products: {}, banners: {} },
      deltaAreas: [
        { id: 'naurangia', data: { areaId: 'naurangia', nameEn: 'Naurangia', isActive: true, sortOrder: 1 } },
      ],
      deltaCategories: [
        {
          id: 'cat-hardware',
          data: {
            categoryId: 'cat-hardware',
            nameEn: 'Tools & Hardware',
            nameHi: 'हार्डवेयर',
            iconKey: 'hardware',
            bgColorHex: '#EFEAFE',
            imageUrl: inlineProdJpeg,
            sortOrder: 2,
            isActive: true,
          },
        },
        { id: 'cat-off', data: { categoryId: 'cat-off', nameEn: 'Disabled', isActive: false } },
      ],
      deltaShops: [
        { id: 'shop_1', data: { shopId: 'shop_1', areaId: 'naurangia', name: 'Jaiswal Materials', isApproved: true, isActive: true } },
      ],
      deltaProducts: [
        // Product has inline JPEG imageUrl, but NO media/prod_p_inline_0 doc exists in deltaMedia!
        {
          id: 'p_inline',
          data: {
            productId: 'p_inline',
            shopId: 'shop_1',
            name: 'Cement Bag',
            categoryId: 'cat-hardware',
            price: 380,
            imageUrl: inlineProdJpeg,
            isActive: true,
            isModeratedBlocked: false,
            approvalStatus: 'approved',
          },
        },
      ],
      deltaBanners: [
        { id: 'ban_old', data: { bannerId: 'ban_old', title: 'Old Promo', isActive: true, sortOrder: 1 } },
      ],
      deltaMedia: [
        { id: 'banner_ban_old_0', data: { mediaId: 'banner_ban_old_0', fullDataUri: bannerFull, thumbDataUri: bannerThumb, isDeleted: false } },
      ],
      runStartedAtIso: '2026-12-28T21:15:00.000Z',
    });

    assert.equal(r1.categoriesCount, 1);
    const categoriesJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/categories.json'), 'utf8'));
    assert.equal(categoriesJson.categories.length, 1);
    assert.equal(categoriesJson.categories[0].categoryId, 'cat-hardware');
    assert.equal(categoriesJson.categories[0].nameHi, 'हार्डवेयर');
    assert.equal(categoriesJson.categories[0].bgColorHex, '#EFEAFE');
    assert.equal(categoriesJson.categories[0].photoMediaId, 'cat_cat-hardware_0');
    assert.equal(categoriesJson.categories[0].thumbUrl, '/images/thumb/cat_cat-hardware_0.jpg');
    assert.equal(fs.existsSync(path.join(outDir, 'images/thumb/cat_cat-hardware_0.jpg')), true);

    const catalogJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/catalogs/shop_1.json'), 'utf8'));
    assert.equal(catalogJson.products[0].photoMediaId, 'prod_p_inline_0');
    assert.equal(catalogJson.products[0].thumbUrl, '/images/thumb/prod_p_inline_0.jpg');
    assert.equal(fs.existsSync(path.join(outDir, 'images/full/prod_p_inline_0.jpg')), true);
    assert.equal(fs.existsSync(path.join(outDir, 'images/thumb/prod_p_inline_0.jpg')), true);

    // Run 2: banner_ban_old_0 is soft-deleted; banners.json MUST clear stale imageUrl/photoMediaId.
    const r2 = applyDeltaAndWriteDist({
      outDir,
      stateDir,
      prevState: r1.nextState,
      deltaMedia: [
        { id: 'banner_ban_old_0', data: { mediaId: 'banner_ban_old_0', isDeleted: true } },
      ],
      runStartedAtIso: '2026-12-28T21:20:00.000Z',
    });
    assert.equal(r2.changed, true);
    const bannersJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/banners.json'), 'utf8'));
    assert.equal(bannersJson.banners[0].photoMediaId, null);
    assert.equal(bannersJson.banners[0].imageUrl, '');
    assert.equal(bannersJson.banners[0].thumbUrl, '');
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

test('publishes daily_spotlight.json and bazaar_feed.json with inline JPEG materialization and priority sorting', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-cdn-spot-feed-'));
  try {
    const outDir = path.join(tmp, 'dist');
    const stateDir = path.join(tmp, 'state');
    const inlineFeedJpeg = 'data:image/jpeg;base64,' + Buffer.from('FEEDJPEG').toString('base64');
    const inlineSpotJpeg = 'data:image/jpeg;base64,' + Buffer.from('SPOTJPEG').toString('base64');

    const res = applyDeltaAndWriteDist({
      outDir,
      stateDir,
      prevState: { lastSyncAt: null, areas: {}, categories: {}, shops: {}, products: {}, banners: {}, feed: {} },
      deltaFeed: [
        {
          id: 'story_low',
          data: {
            feedId: 'story_low',
            type: 'seller_story',
            title: 'Low Priority Story',
            imageUrl: inlineFeedJpeg,
            area: 'naurangia',
            isPublished: true,
            priority: 1,
            createdAt: '2026-12-28T10:00:00.000Z',
          },
        },
        {
          id: 'update_high',
          data: {
            feedId: 'update_high',
            type: 'local_update',
            title: 'Market Notice',
            area: 'all',
            isPublished: true,
            priority: 10,
            createdAt: '2026-12-28T09:00:00.000Z',
          },
        },
        {
          id: 'draft_hidden',
          data: {
            feedId: 'draft_hidden',
            type: 'how_to_use',
            title: 'Unpublished Draft',
            isPublished: false,
            priority: 99,
          },
        },
      ],
      dailySpotlight: {
        shopOfTheDay: {
          shopId: 'shop_1',
          shopName: 'Verma Kirana',
          area: 'naurangia',
          tagline: 'Best rates daily',
          imageUrl: inlineSpotJpeg,
          isActive: true,
        },
        productOfTheDay: {
          productId: 'prod_1',
          shopId: 'shop_1',
          shopName: 'Verma Kirana',
          productName: 'Mustard Oil',
          price: 140,
          mrp: 165,
          isActive: true,
        },
        updatedAt: '2026-12-28T12:00:00.000Z',
      },
      runStartedAtIso: '2026-12-28T12:05:00.000Z',
    });

    assert.equal(res.feedCount, 2);
    const feedJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/bazaar_feed.json'), 'utf8'));
    assert.equal(feedJson.items.length, 2);
    assert.equal(feedJson.items[0].feedId, 'update_high');
    assert.equal(feedJson.items[1].feedId, 'story_low');
    assert.equal(feedJson.items[1].imageUrl, '/images/full/feed_story_low_0.jpg');
    assert.equal(fs.existsSync(path.join(outDir, 'images/thumb/feed_story_low_0.jpg')), true);

    const spotJson = JSON.parse(fs.readFileSync(path.join(outDir, 'data/daily_spotlight.json'), 'utf8'));
    assert.equal(spotJson.shopOfTheDay.isActive, true);
    assert.equal(spotJson.shopOfTheDay.imageUrl, '/images/full/spotlight_shop_shop_1.jpg');
    assert.equal(fs.existsSync(path.join(outDir, 'images/full/spotlight_shop_shop_1.jpg')), true);

    const manifest = JSON.parse(fs.readFileSync(path.join(outDir, 'data/manifest.json'), 'utf8'));
    assert.equal(manifest.feedCount, 2);
    assert.equal(manifest.hasSpotlight, true);
    assert.match(manifest.contentHash, /^[a-f0-9]{64}$/);
    assert.equal(manifest.version, manifest.contentHash.slice(0, 12));

    // Static legal pages copied cleanly for Play Console URLs
    assert.equal(fs.existsSync(path.join(outDir, 'privacy-policy.html')), true);
    assert.equal(fs.existsSync(path.join(outDir, 'privacy-policy/index.html')), true);
    assert.equal(fs.existsSync(path.join(outDir, 'account-deletion.html')), true);
    assert.equal(fs.existsSync(path.join(outDir, 'account-deletion/index.html')), true);
    assert.match(
      fs.readFileSync(path.join(outDir, 'privacy-policy.html'), 'utf8'),
      /Naurangiabazaar@gmail\.com/,
    );
    assert.match(
      fs.readFileSync(path.join(outDir, 'account-deletion.html'), 'utf8'),
      /Delete Account Permanently|Request Account/,
    );

    // Timestamp-only fields (generatedAt / publishedAt) do not alter contentHash
    const hashBeforeTimestamp = computeOutputContentHash(outDir);
    const categoriesPath = path.join(outDir, 'data/categories.json');
    const categoriesJson = JSON.parse(fs.readFileSync(categoriesPath, 'utf8'));
    categoriesJson.generatedAt = '2099-01-01T00:00:00Z';
    fs.writeFileSync(categoriesPath, JSON.stringify(categoriesJson, null, 2));
    assert.equal(computeOutputContentHash(outDir), hashBeforeTimestamp);
    assert.deepEqual(stripVolatileTimestamps({ a: 1, publishedAt: 'x', generatedAt: 'y' }), { a: 1 });
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});
