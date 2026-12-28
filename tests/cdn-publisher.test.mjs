import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import {
  applyDeltaAndWriteDist,
  estimateDocReadUnits,
  serializePublicProduct,
  serializePublicShop,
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

  // Run 2: weekly reconcile WITHOUT media reads removes orphaned image file.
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
  assert.equal(r2.productsCount, 0);
  // m_orphan (2 files) + m_prod_1 (2 files) cleaned up with ZERO media reads!
  assert.equal(r2.orphanedRemoved, 4);
  assert.equal(fs.existsSync(path.join(outDir, 'images/full/m_orphan.jpg')), false);
  assert.equal(fs.existsSync(path.join(outDir, 'images/full/m_prod_1.jpg')), false);
  assert.ok(fs.existsSync(path.join(outDir, 'images/full/m_shop_a.jpg')));

  // Clean temp dir.
  fs.rmSync(tmp, { recursive: true, force: true });
});
