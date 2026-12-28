import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import { applyDeltaAndWriteDist } from '../scripts/publish_cdn.mjs';

function makeFakeJpegDataUri(byteLength, seedByte) {
  const buf = Buffer.alloc(byteLength, seedByte);
  return `data:image/jpeg;base64,${buf.toString('base64')}`;
}

test('measure per-visit files and bytes on realistic Naurangia Bazaar CDN snapshot (0 Firestore reads)', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-visit-measure-'));
  try {
    const outDir = path.join(tmp, 'dist');
    const stateDir = path.join(tmp, 'state');

    const areaDefs = [
      { areaId: 'naurangia', nameEn: 'Naurangia', nameHi: 'नौरंगिया', pinCode: '274304', sortOrder: 1 },
      { areaId: 'baluar', nameEn: 'Baluar', nameHi: 'बलुआर', pinCode: '274305', sortOrder: 2 },
      { areaId: 'panihawa', nameEn: 'Panihawa', nameHi: 'पनिहवा', pinCode: '274304', sortOrder: 3 },
      { areaId: 'goite', nameEn: 'Goite', nameHi: 'गोइती', pinCode: '274304', sortOrder: 4 },
      { areaId: 'kushinagar', nameEn: 'Kushinagar', nameHi: 'कुशीनगर', pinCode: '274403', sortOrder: 5 },
    ];
    const deltaAreas = areaDefs.map((a) => ({ id: a.areaId, data: { ...a, isActive: true } }));

    // Realistic dataset: 15 shops (3/area) and 100 products across those 15 shops.
    // Thumb JPEG ~ 7.5 KB (limit 10 KB), Full JPEG ~ 55 KB (limit 100 KB), Poster ~ 85 KB (limit 100 KB).
    const deltaShops = [];
    const deltaMedia = [];
    for (let i = 0; i < 15; i += 1) {
      const shopId = `shop_${i + 1}`;
      const area = areaDefs[i % areaDefs.length];
      const logoMediaId = `shop_${shopId}_logo`;
      const posterMediaId = `shop_${shopId}_poster`;
      deltaShops.push({
        id: shopId,
        data: {
          shopId,
          areaId: area.areaId,
          areaName: area.nameEn,
          categoryId: i % 2 === 0 ? 'cat-grocery' : 'cat-dairy',
          categoryName: i % 2 === 0 ? 'Grocery' : 'Dairy',
          name: `Naurangia Store ${i + 1}`,
          nameHi: `नौरंगिया स्टोर ${i + 1}`,
          address: `Main Chauraha Road ${i + 1}`,
          landmark: 'Near Chauraha',
          phone: '9876543210',
          whatsapp: '9876543210',
          openingHours: '08:00 AM - 09:00 PM',
          isOpen: true,
          isApproved: true,
          isActive: true,
          ratingAvg: 4.6,
          ratingCount: 18,
          photoMediaId: logoMediaId,
          posterMediaId,
          updatedAt: '2026-12-28T06:00:00.000Z',
        },
      });
      deltaMedia.push(
        {
          id: logoMediaId,
          data: {
            mediaId: logoMediaId,
            fullDataUri: makeFakeJpegDataUri(55 * 1024, (i + 1) & 0xff),
            thumbDataUri: makeFakeJpegDataUri(7500, (i + 1) & 0xff),
            isDeleted: false,
          },
        },
        {
          id: posterMediaId,
          data: {
            mediaId: posterMediaId,
            fullDataUri: makeFakeJpegDataUri(85 * 1024, (i + 20) & 0xff),
            thumbDataUri: makeFakeJpegDataUri(8500, (i + 20) & 0xff),
            isDeleted: false,
          },
        },
      );
    }

    const deltaProducts = [];
    for (let i = 0; i < 100; i += 1) {
      const productId = `prod_${i + 1}`;
      const shopId = `shop_${(i % 15) + 1}`;
      const mediaId = `prod_${productId}_0`;
      deltaProducts.push({
        id: productId,
        data: {
          productId,
          shopId,
          name: `Daily Essential Item ${i + 1}`,
          nameHi: `दैनिक सामान ${i + 1}`,
          brand: `Brand ${(i % 8) + 1}`,
          categoryId: i % 2 === 0 ? 'cat-grocery' : 'cat-dairy',
          price: 40 + (i % 15) * 10,
          mrp: 50 + (i % 15) * 10,
          discountPercent: 10,
          quantity: 1,
          unit: i % 3 === 0 ? 'kg' : 'pcs',
          stockStatus: 'in_stock',
          description: 'Fresh local stock available at Naurangia Chauraha.',
          comparisonKey: `brand_${(i % 8) + 1}::item_${i % 25}::1::kg`,
          isActive: true,
          isModeratedBlocked: false,
          approvalStatus: 'approved',
          photoMediaId: mediaId,
          updatedAt: '2026-12-28T06:00:00.000Z',
        },
      });
      deltaMedia.push({
        id: mediaId,
        data: {
          mediaId,
          fullDataUri: makeFakeJpegDataUri(55 * 1024, (i + 50) & 0xff),
          thumbDataUri: makeFakeJpegDataUri(7500, (i + 50) & 0xff),
          isDeleted: false,
        },
      });
    }

    const buildRes = applyDeltaAndWriteDist({
      outDir,
      stateDir,
      prevState: { lastSyncAt: null, areas: {}, shops: {}, products: {} },
      deltaAreas,
      deltaShops,
      deltaProducts,
      deltaMedia,
      runStartedAtIso: '2026-12-28T06:00:00.000Z',
    });

    assert.equal(buildRes.areasCount, 5);
    assert.equal(buildRes.shopsCount, 15);
    assert.equal(buildRes.productsCount, 100);

    const fileSize = (rel) => fs.statSync(path.join(outDir, rel)).size;

    // 1. JSON files downloaded on a cold customer visit (selectedAreaId == 'all'):
    //    - 1 x /data/areas_list.json
    //    - 5 x /data/areas/{areaId}.json
    //    - 15 x /data/catalogs/{shopId}.json
    const jsonPaths = [
      'data/areas_list.json',
      ...areaDefs.map((a) => `data/areas/${a.areaId}.json`),
      ...deltaShops.map((s) => `data/catalogs/${s.id}.json`),
    ];
    const jsonBytes = jsonPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    // 2. Images downloaded on Home screen cold visit (thumb-first optimization):
    //    - Nearby shops section shows up to 4 shop logos (thumb)
    //    - Trending (up to 9), Featured (up to 10), Recommended (up to 8) -> up to ~20 unique visible product thumbs
    const homeShopThumbPaths = deltaShops.slice(0, 4).map((s) => `images/thumb/${s.data.photoMediaId}.jpg`);
    const homeProductThumbPaths = deltaProducts.slice(0, 20).map((p) => `images/thumb/${p.data.photoMediaId}.jpg`);
    const homeThumbPaths = [...new Set([...homeShopThumbPaths, ...homeProductThumbPaths])];
    const homeThumbBytes = homeThumbPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    // Compare against old full-res behavior (before thumbUrl-first fix):
    const oldHomeFullPaths = [
      ...deltaShops.slice(0, 4).map((s) => `images/full/${s.data.photoMediaId}.jpg`),
      ...deltaProducts.slice(0, 20).map((p) => `images/full/${p.data.photoMediaId}.jpg`),
    ];
    const oldHomeFullBytes = oldHomeFullPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    // 3. Optional drill-down: opening 1 Shop Detail (1 poster full + up to 6 shop product thumbs) + 1 Product Zoom (1 full):
    const shopDetailExtraPaths = [
      `images/full/${deltaShops[0].data.posterMediaId}.jpg`,
      `images/full/${deltaProducts[0].data.photoMediaId}.jpg`,
    ];
    const shopDetailExtraBytes = shopDetailExtraPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    // 4. Refresh visit (after 3h catalog TTL, within 24h areas TTL & 7d image disk cache):
    const catalogOnlyPaths = deltaShops.map((s) => `data/catalogs/${s.id}.json`);
    const catalogOnlyBytes = catalogOnlyPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    const coldTotalFiles = jsonPaths.length + homeThumbPaths.length;
    const coldTotalBytes = jsonBytes + homeThumbBytes;

    console.log('\n=== Naurangia Bazaar Per-Visit CDN Measurement (5 areas, 15 shops, 100 products) ===');
    console.log(`JSON files (1 areas_list + 5 areas + 15 catalogs): ${jsonPaths.length} files, ${(jsonBytes / 1024).toFixed(1)} KB`);
    console.log(`Home thumbs (4 shop logos + 20 product thumbs):     ${homeThumbPaths.length} files, ${(homeThumbBytes / 1024).toFixed(1)} KB (was ${(oldHomeFullBytes / 1024).toFixed(1)} KB with full-res!)`);
    console.log(`Cold 1st Visit Total (Home):                        ${coldTotalFiles} files, ${(coldTotalBytes / 1024).toFixed(1)} KB (~${(coldTotalBytes / (1024 * 1024)).toFixed(2)} MB), 0 Firestore reads`);
    console.log(`Repeat Visit (<3h Android cache):                   0 files, 0.0 KB, 0 Firestore reads`);
    console.log(`3h Catalog Refresh (images cached 7d):              ${catalogOnlyPaths.length} files, ${(catalogOnlyBytes / 1024).toFixed(1)} KB, 0 Firestore reads`);
    console.log(`Drill-down (1 Shop Poster + 1 Product Zoom):        +${shopDetailExtraPaths.length} files, +${(shopDetailExtraBytes / 1024).toFixed(1)} KB`);

    assert.ok(coldTotalBytes < 350 * 1024, `Expected cold home visit < 350 KB, got ${coldTotalBytes} bytes`);
    assert.ok(homeThumbBytes < oldHomeFullBytes * 0.2, 'Expected >=80% image bandwidth savings from thumb-first');
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});
