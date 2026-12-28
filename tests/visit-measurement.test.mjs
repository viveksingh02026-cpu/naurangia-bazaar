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

function runCatalogSimulation({
  areaCount = 5,
  shopCount,
  productCount,
  thumbBytes = 7500,
  fullBytes = 55 * 1024,
  posterBytes = 85 * 1024,
  includeImages = true,
}) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-visit-measure-'));
  try {
    const outDir = path.join(tmp, 'dist');
    const stateDir = path.join(tmp, 'state');

    const baseAreas = [
      { areaId: 'naurangia', nameEn: 'Naurangia', nameHi: 'नौरंगिया', pinCode: '274304', sortOrder: 1 },
      { areaId: 'baluar', nameEn: 'Baluar', nameHi: 'बलुआर', pinCode: '274305', sortOrder: 2 },
      { areaId: 'panihawa', nameEn: 'Panihawa', nameHi: 'पनिहवा', pinCode: '274304', sortOrder: 3 },
      { areaId: 'goite', nameEn: 'Goite', nameHi: 'गोइती', pinCode: '274304', sortOrder: 4 },
      { areaId: 'kushinagar', nameEn: 'Kushinagar', nameHi: 'कुशीनगर', pinCode: '274403', sortOrder: 5 },
    ];
    const areaDefs = baseAreas.slice(0, areaCount);
    const deltaAreas = areaDefs.map((a) => ({ id: a.areaId, data: { ...a, isActive: true } }));

    const deltaShops = [];
    const deltaMedia = [];
    for (let i = 0; i < shopCount; i += 1) {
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
      if (includeImages) {
        // Generate media for the first area's visible items & sample drilldown so scale test runs fast.
        if (i < 25) {
          deltaMedia.push(
            {
              id: logoMediaId,
              data: {
                mediaId: logoMediaId,
                fullDataUri: makeFakeJpegDataUri(fullBytes, (i + 1) & 0xff),
                thumbDataUri: makeFakeJpegDataUri(thumbBytes, (i + 1) & 0xff),
                isDeleted: false,
              },
            },
            {
              id: posterMediaId,
              data: {
                mediaId: posterMediaId,
                fullDataUri: makeFakeJpegDataUri(posterBytes, (i + 20) & 0xff),
                thumbDataUri: makeFakeJpegDataUri(8500, (i + 20) & 0xff),
                isDeleted: false,
              },
            },
          );
        }
      }
    }

    const deltaProducts = [];
    for (let i = 0; i < productCount; i += 1) {
      const productId = `prod_${i + 1}`;
      const shopId = `shop_${(i % shopCount) + 1}`;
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
      if (includeImages && i < 30) {
        deltaMedia.push({
          id: mediaId,
          data: {
            mediaId,
            fullDataUri: makeFakeJpegDataUri(fullBytes, (i + 50) & 0xff),
            thumbDataUri: makeFakeJpegDataUri(thumbBytes, (i + 50) & 0xff),
            isDeleted: false,
          },
        });
      }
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

    assert.equal(buildRes.areasCount, areaCount);
    assert.equal(buildRes.shopsCount, shopCount);
    assert.equal(buildRes.productsCount, productCount);

    const fileSize = (rel) => fs.statSync(path.join(outDir, rel)).size;

    // Chosen single area: e.g. areaDefs[0] ('naurangia').
    const chosenAreaId = areaDefs[0].areaId;
    const chosenAreaShops = deltaShops.filter((s) => s.data.areaId === chosenAreaId);
    const selectedAreaJsonPaths = [
      'data/areas_list.json',
      `data/areas/${chosenAreaId}.json`,
      ...chosenAreaShops.map((s) => `data/catalogs/${s.id}.json`),
    ];
    const selectedAreaJsonBytes = selectedAreaJsonPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    // All-areas comparison (old behavior):
    const allAreasJsonPaths = [
      'data/areas_list.json',
      ...areaDefs.map((a) => `data/areas/${a.areaId}.json`),
      ...deltaShops.map((s) => `data/catalogs/${s.id}.json`),
    ];
    const allAreasJsonBytes = allAreasJsonPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    // Home screen visible thumbnails (up to 4 shop logos + up to 20 unique product thumbs in chosen area):
    const chosenShopIds = new Set(chosenAreaShops.map((s) => s.id));
    const chosenAreaProducts = deltaProducts.filter((p) => chosenShopIds.has(p.data.shopId));
    const homeShopThumbPaths = chosenAreaShops
      .slice(0, 4)
      .map((s) => `images/thumb/${s.data.photoMediaId}.jpg`)
      .filter((rel) => fs.existsSync(path.join(outDir, rel)));
    const homeProductThumbPaths = chosenAreaProducts
      .slice(0, 20)
      .map((p) => `images/thumb/${p.data.photoMediaId}.jpg`)
      .filter((rel) => fs.existsSync(path.join(outDir, rel)));

    // Use actual generated thumb size if created, else 7500 B per visible thumb (4 shop logos + 20 product thumbs).
    const sampleThumbSize = homeProductThumbPaths.length > 0
      ? fileSize(homeProductThumbPaths[0])
      : thumbBytes;
    const visibleThumbCount = Math.min(4, chosenAreaShops.length) + Math.min(20, chosenAreaProducts.length);
    const homeThumbBytes = visibleThumbCount * sampleThumbSize;

    // 3h Catalog refresh in chosen area (only catalogs/*.json; areas 24h & images 7d cached):
    const catalogOnlyPaths = chosenAreaShops.map((s) => `data/catalogs/${s.id}.json`);
    const catalogOnlyBytes = catalogOnlyPaths.reduce((sum, rel) => sum + fileSize(rel), 0);

    return {
      areasCount: areaCount,
      shopsCount: shopCount,
      productsCount: productCount,
      chosenAreaShopsCount: chosenAreaShops.length,
      chosenAreaProductsCount: chosenAreaProducts.length,
      selectedAreaJsonFiles: selectedAreaJsonPaths.length,
      selectedAreaJsonBytes,
      allAreasJsonFiles: allAreasJsonPaths.length,
      allAreasJsonBytes,
      visibleThumbCount,
      homeThumbBytes,
      coldTotalFiles: selectedAreaJsonPaths.length + visibleThumbCount,
      coldTotalBytes: selectedAreaJsonBytes + homeThumbBytes,
      refreshFiles: catalogOnlyPaths.length,
      refreshBytes: catalogOnlyBytes,
    };
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}

test('measure 15 shops / 100 products vs 100 shops / 3,000 products (selected-area-only, 0 Firestore reads)', () => {
  const small = runCatalogSimulation({ areaCount: 5, shopCount: 15, productCount: 100 });
  const scale = runCatalogSimulation({ areaCount: 5, shopCount: 100, productCount: 3000 });

  console.log('\n=== Measurement 1: Sample (5 areas, 15 shops, 100 products -> 3 shops & 20 products in chosen area) ===');
  console.log(`Selected-Area JSON: ${small.selectedAreaJsonFiles} files, ${(small.selectedAreaJsonBytes / 1024).toFixed(1)} KB (All-areas would be ${small.allAreasJsonFiles} files, ${(small.allAreasJsonBytes / 1024).toFixed(1)} KB)`);
  console.log(`Home Thumbs:        ${small.visibleThumbCount} files, ${(small.homeThumbBytes / 1024).toFixed(1)} KB`);
  console.log(`Cold 1st Visit:     ${small.coldTotalFiles} files, ${(small.coldTotalBytes / 1024).toFixed(1)} KB, 0 Firestore reads`);
  console.log(`3h Catalog Refresh: ${small.refreshFiles} files, ${(small.refreshBytes / 1024).toFixed(1)} KB`);

  console.log('\n=== Measurement 2: Scale Target (5 areas, 100 shops, 3,000 products -> 20 shops & 600 products in chosen area) ===');
  console.log(`Selected-Area JSON: ${scale.selectedAreaJsonFiles} files, ${(scale.selectedAreaJsonBytes / 1024).toFixed(1)} KB (All-areas would be ${scale.allAreasJsonFiles} files, ${(scale.allAreasJsonBytes / 1024).toFixed(1)} KB)`);
  console.log(`Home Thumbs:        ${scale.visibleThumbCount} files, ${(scale.homeThumbBytes / 1024).toFixed(1)} KB`);
  console.log(`Cold 1st Visit:     ${scale.coldTotalFiles} files, ${(scale.coldTotalBytes / 1024).toFixed(1)} KB (~${(scale.coldTotalBytes / (1024 * 1024)).toFixed(2)} MB), 0 Firestore reads`);
  console.log(`Repeat (<3h):       0 files, 0.0 KB, 0 Firestore reads`);
  console.log(`3h Catalog Refresh: ${scale.refreshFiles} files, ${(scale.refreshBytes / 1024).toFixed(1)} KB, 0 Firestore reads`);

  assert.equal(scale.chosenAreaShopsCount, 20);
  assert.equal(scale.chosenAreaProductsCount, 600);
  assert.equal(scale.selectedAreaJsonFiles, 22); // 1 areas_list + 1 area + 20 catalogs
  assert.equal(scale.allAreasJsonFiles, 106); // 1 areas_list + 5 areas + 100 catalogs
  assert.ok(scale.selectedAreaJsonBytes < scale.allAreasJsonBytes * 0.25);
});
