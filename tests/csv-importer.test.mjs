import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';

import {
  buildProductId,
  buildProductPayload,
  mapCsvCategoryToAppCategoryId,
  normalizeUnit,
  parseCsvCatalog,
  parsePackageQuantity,
  parsePriceRangeMax,
  slugifySubcategory,
} from '../scripts/import_csv_catalog.mjs';

test('CSV importer normalizes units, quantities, MRP ranges, and category mappings', () => {
  assert.equal(normalizeUnit('gram'), 'g');
  assert.equal(normalizeUnit('piece'), 'pcs');
  assert.equal(normalizeUnit('packet'), 'pack');
  assert.equal(normalizeUnit('litre'), 'litre');
  assert.equal(parsePackageQuantity('250 g', 'g'), 250);
  assert.equal(parsePackageQuantity('1.5 L', 'litre'), 1.5);
  assert.equal(parsePriceRangeMax('₹35–₹45', 40), 45);
  assert.equal(parsePriceRangeMax('₹35–₹40', 40), null);
  assert.equal(slugifySubcategory('Pulse & Gram Flour'), 'pulse_gram_flour');
  assert.equal(
    mapCsvCategoryToAppCategoryId('Milk & Dairy Products', 'Liquid Milk'),
    'xEsBKwEdUHc5X4157dbW',
  );
  assert.equal(
    mapCsvCategoryToAppCategoryId('Household Cleaning Products', 'Floor & Surface Cleaners'),
    'cat-home',
  );
  assert.equal(
    mapCsvCategoryToAppCategoryId('Atta, Maida & Flour', 'Wheat Flour'),
    'cat-grocery',
  );
});

test('Full Purvanchal Kirana CSV parses cleanly with 1,192 unique valid products', () => {
  const csvPath = path.resolve('scripts/data/purvanchal_kirana_catalogue.csv');
  const rows = parseCsvCatalog(fs.readFileSync(csvPath, 'utf8'));
  assert.equal(rows.length, 1192);

  const ids = new Set();
  const subcats = new Set();
  const validUnits = new Set(['kg', 'g', 'litre', 'ml', 'pcs', 'pack', 'dozen', 'box', 'bottle', 'bag']);

  for (const row of rows) {
    const built = buildProductPayload(row);
    assert.ok(!ids.has(built.productId), `Duplicate productId ${built.productId}`);
    ids.add(built.productId);
    subcats.add(built.subSlug);

    const d = built.docData;
    assert.equal(d.shopId, 'WK8PvZlS18LLiIRAGVgE');
    assert.ok(d.name.length >= 1 && d.name.length <= 140);
    assert.ok(d.nameHi.length <= 140);
    assert.ok(d.price > 0);
    assert.ok(d.quantity > 0);
    assert.ok(validUnits.has(d.unit), `Invalid unit ${d.unit}`);
    assert.ok(d.imageUrl.startsWith('https://naurangia-bazaar.pages.dev/images/thumb/subcat_'));
    assert.equal(d.approvalStatus, 'approved');
    assert.equal(d.isActive, true);
  }

  assert.equal(ids.size, 1192);
  assert.equal(subcats.size, 130);
  assert.equal(buildProductId('WK8PvZlS18LLiIRAGVgE', rows[0]), buildProductId('WK8PvZlS18LLiIRAGVgE', rows[0]));
});
