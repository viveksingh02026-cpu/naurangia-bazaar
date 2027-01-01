import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import {
  buildProductId,
  buildProductPayload,
  generateAiImageWithGeminiApi,
  generateMissingAiImages,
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

test('Gemini API image helper retries transient 503 and falls back across models cleanly', async () => {
  const fakePngBase64 = Buffer.from('fake-png-bytes').toString('base64');
  const calls = [];
  const sleeps = [];

  const mockFetch = async (url) => {
    calls.push(url);
    if (url.includes('gemini-3.1-flash-lite-image') && calls.length === 1) {
      return new Response(JSON.stringify({ error: { code: 503, message: 'High demand' } }), {
        status: 503,
        headers: { 'content-type': 'application/json' },
      });
    }
    if (url.includes('gemini-3.1-flash-lite-image')) {
      return new Response(JSON.stringify({ error: { code: 404, message: 'Model not found' } }), {
        status: 404,
        headers: { 'content-type': 'application/json' },
      });
    }
    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [{ inlineData: { mimeType: 'image/png', data: fakePngBase64 } }],
            },
          },
        ],
      }),
      { status: 200, headers: { 'content-type': 'application/json' } },
    );
  };

  const result = await generateAiImageWithGeminiApi({
    apiKey: 'test-key',
    meta: { slug: 'mustard_oil', subcategory: 'Mustard Oil', category: 'Cooking Oil', sampleProduct: 'Kachi Ghani Mustard Oil' },
    models: ['gemini-3.1-flash-lite-image', 'gemini-3.1-flash-image'],
    fetchImpl: mockFetch,
    sleepFn: async (ms) => sleeps.push(ms),
    randomFn: () => 0,
    maxRetriesPerModel: 1,
  });

  assert.equal(result.model, 'gemini-3.1-flash-image');
  assert.equal(result.ext, '.png');
  assert.deepEqual(result.unsupportedModels, ['gemini-3.1-flash-lite-image']);
  assert.equal(Buffer.compare(result.buffer, Buffer.from('fake-png-bytes')), 0);
  assert.equal(sleeps.length, 1);
  assert.equal(sleeps[0], 2000);
});

test('generateMissingAiImages generates missing subcategories only and stops cleanly on repeated hard quota errors', async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'nb-subcat-test-'));
  fs.writeFileSync(path.join(tmpDir, 'wheat_flour.jpg'), Buffer.from('already-there'));

  const subcatMeta = new Map([
    ['wheat_flour', { slug: 'wheat_flour', category: 'Atta', subcategory: 'Wheat Flour', sampleProduct: 'Chakki Atta' }],
    ['mustard_oil', { slug: 'mustard_oil', category: 'Oils', subcategory: 'Mustard Oil', sampleProduct: 'Mustard Oil' }],
    ['salt', { slug: 'salt', category: 'Spices', subcategory: 'Salt', sampleProduct: 'Iodized Salt' }],
    ['tea', { slug: 'tea', category: 'Beverages', subcategory: 'Tea', sampleProduct: 'CTC Tea' }],
  ]);

  let idx = 0;
  const report = await generateMissingAiImages({
    subcatMeta,
    imagesDir: tmpDir,
    apiKey: 'test-key',
    concurrency: 1,
    delayMs: 0,
    sleepFn: async () => {},
    generateFn: async ({ meta }) => {
      idx++;
      if (meta.slug === 'mustard_oil') {
        return { buffer: Buffer.from('oil-img'), mimeType: 'image/jpeg', ext: '.jpg', model: 'gemini-3.1-flash-image', unsupportedModels: [] };
      }
      const err = new Error('Quota limit: 0');
      err.quotaExhausted = true;
      throw err;
    },
  });

  assert.equal(idx, 3);
  assert.deepEqual(report.generatedSlugs, ['mustard_oil']);
  assert.equal(report.failedSlugs.length, 2);
  assert.equal(report.stoppedReason, 'quota_exhausted');
  assert.ok(fs.existsSync(path.join(tmpDir, 'mustard_oil.jpg')));

  fs.rmSync(tmpDir, { recursive: true, force: true });
});
