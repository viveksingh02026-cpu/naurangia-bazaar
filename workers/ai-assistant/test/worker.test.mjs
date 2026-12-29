import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import test from 'node:test';
import zlib from 'node:zlib';

import {
  clearJwkCacheForTests,
  verifyFirebaseIdToken,
} from '../src/auth.ts';
import {
  detectMimeType,
  normalizeUnit,
  parseXlsxBytes,
  sanitizeExtractedProduct,
} from '../src/parsers.ts';
import { handleWorkerRequest } from '../src/index.ts';

function toBase64Url(input) {
  const buf = typeof input === 'string' ? Buffer.from(input, 'utf8') : Buffer.from(input);
  return buf.toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function generateTestRsaKeypair() {
  const pair = await crypto.subtle.generateKey(
    {
      name: 'RSASSA-PKCS1-v1_5',
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: 'SHA-256',
    },
    true,
    ['sign', 'verify'],
  );
  const publicJwk = await crypto.subtle.exportKey('jwk', pair.publicKey);
  return {
    privateKey: pair.privateKey,
    publicJwk: { ...publicJwk, kid: 'test-kid-1', alg: 'RS256', use: 'sig' },
  };
}

async function signJwt(privateKey, header, claims) {
  const h = toBase64Url(JSON.stringify(header));
  const p = toBase64Url(JSON.stringify(claims));
  const signingInput = new TextEncoder().encode(`${h}.${p}`);
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', privateKey, signingInput);
  return `${h}.${p}.${toBase64Url(sig)}`;
}

function buildMinimalZip(files) {
  // Builds a valid stored/deflated ZIP archive in-memory for XLSX/ZIP parser tests.
  const localParts = [];
  const centralParts = [];
  let offset = 0;

  for (const file of files) {
    const nameBytes = Buffer.from(file.name, 'utf8');
    const raw = Buffer.from(file.content, 'utf8');
    const compressed = file.deflate ? zlib.deflateRawSync(raw) : raw;
    const method = file.deflate ? 8 : 0;

    const local = Buffer.alloc(30 + nameBytes.length);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(method, 8);
    local.writeUInt32LE(compressed.length, 18);
    local.writeUInt32LE(raw.length, 22);
    local.writeUInt16LE(nameBytes.length, 26);
    nameBytes.copy(local, 30);

    const central = Buffer.alloc(46 + nameBytes.length);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(method, 10);
    central.writeUInt32LE(compressed.length, 20);
    central.writeUInt32LE(raw.length, 24);
    central.writeUInt16LE(nameBytes.length, 28);
    central.writeUInt32LE(offset, 42);
    nameBytes.copy(central, 46);

    localParts.push(local, compressed);
    centralParts.push(central);
    offset += local.length + compressed.length;
  }

  const centralDir = Buffer.concat(centralParts);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(files.length, 8);
  eocd.writeUInt16LE(files.length, 10);
  eocd.writeUInt32LE(centralDir.length, 12);
  eocd.writeUInt32LE(offset, 16);

  return new Uint8Array(Buffer.concat([...localParts, centralDir, eocd]));
}

test('verifyFirebaseIdToken validates RS256 signature, aud, iss, and exp', async () => {
  clearJwkCacheForTests();
  const { privateKey, publicJwk } = await generateTestRsaKeypair();
  const now = Math.floor(Date.now() / 1000);
  const jwksByKid = new Map([['test-kid-1', publicJwk]]);

  const validToken = await signJwt(
    privateKey,
    { alg: 'RS256', kid: 'test-kid-1', typ: 'JWT' },
    {
      aud: 'naurangia-bazaar-new',
      iss: 'https://securetoken.google.com/naurangia-bazaar-new',
      sub: 'seller-uid-1',
      email: 'seller@shop.in',
      email_verified: true,
      iat: now - 30,
      auth_time: now - 30,
      exp: now + 3600,
    },
  );

  const verified = await verifyFirebaseIdToken(validToken, 'naurangia-bazaar-new', {
    nowSeconds: now,
    jwksByKid,
  });
  assert.equal(verified.uid, 'seller-uid-1');
  assert.equal(verified.email, 'seller@shop.in');
  assert.equal(verified.emailVerified, true);

  const expiredToken = await signJwt(
    privateKey,
    { alg: 'RS256', kid: 'test-kid-1' },
    {
      aud: 'naurangia-bazaar-new',
      iss: 'https://securetoken.google.com/naurangia-bazaar-new',
      sub: 'seller-uid-1',
      iat: now - 4000,
      auth_time: now - 4000,
      exp: now - 10,
    },
  );
  await assert.rejects(
    () =>
      verifyFirebaseIdToken(expiredToken, 'naurangia-bazaar-new', {
        nowSeconds: now,
        jwksByKid,
      }),
    (err) => err.code === 'token-expired',
  );

  const wrongAudToken = await signJwt(
    privateKey,
    { alg: 'RS256', kid: 'test-kid-1' },
    {
      aud: 'other-firebase-project',
      iss: 'https://securetoken.google.com/naurangia-bazaar-new',
      sub: 'seller-uid-1',
      iat: now - 10,
      auth_time: now - 10,
      exp: now + 3600,
    },
  );
  await assert.rejects(
    () =>
      verifyFirebaseIdToken(wrongAudToken, 'naurangia-bazaar-new', {
        nowSeconds: now,
        jwksByKid,
      }),
    (err) => err.code === 'invalid-audience',
  );

  const tamperedToken = `${validToken.slice(0, -4)}AAAA`;
  await assert.rejects(
    () =>
      verifyFirebaseIdToken(tamperedToken, 'naurangia-bazaar-new', {
        nowSeconds: now,
        jwksByKid,
      }),
    (err) => err.code === 'invalid-signature',
  );
});

test('parsers normalize units, detect magic bytes, parse deflated XLSX, and sanitize products', async () => {
  assert.equal(normalizeUnit('KGS'), 'kg');
  assert.equal(normalizeUnit('ltr'), 'litre');
  assert.equal(normalizeUnit('pkt'), 'pack');
  assert.equal(normalizeUnit('bori'), 'bag');

  const jpegMagic = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);
  assert.equal(detectMimeType('photo.bin', jpegMagic).mime, 'image/jpeg');

  const xlsxBytes = buildMinimalZip([
    {
      name: 'xl/sharedStrings.xml',
      deflate: true,
      content:
        '<?xml version="1.0"?><sst><si><t>Product Name</t></si><si><t>Price</t></si><si><t>Aashirvaad Atta 5kg</t></si></sst>',
    },
    {
      name: 'xl/worksheets/sheet1.xml',
      deflate: true,
      content:
        '<?xml version="1.0"?><worksheet><sheetData><row><c t="s"><v>0</v></c><c t="s"><v>1</v></c></row><row><c t="s"><v>2</v></c><c><v>245</v></c></row></sheetData></worksheet>',
    },
  ]);

  const parsedXlsx = await parseXlsxBytes(xlsxBytes);
  assert.match(parsedXlsx, /Product Name \| Price/);
  assert.match(parsedXlsx, /Aashirvaad Atta 5kg \| 245/);

  const categories = [
    { categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना' },
    { categoryId: 'cat-fashion', nameEn: 'Fashion & Wear', nameHi: 'फैशन' },
  ];

  const sanitized = sanitizeExtractedProduct(
    {
      name: 'Mustard Oil',
      nameHi: 'सरसों का तेल',
      brand: 'Fortune',
      suggestedCategoryId: 'unknown-cat',
      suggestedCategoryName: '',
      price: 0,
      mrp: 190,
      quantity: 1,
      unit: 'ltr',
      description: 'Kachi Ghani Mustard Oil 1L bottle',
      matchedImageFileName: '',
    },
    categories,
  );

  assert.equal(sanitized.suggestedCategoryId, 'cat-grocery');
  assert.equal(sanitized.unit, 'litre');
  assert.equal(sanitized.price, 0);
  assert.equal(sanitized.mrp, null); // MRP stripped when price is 0
  assert.ok(sanitized.missingFields.includes('price'));
  assert.ok(sanitized.missingFields.includes('image'));
});

test('handleWorkerRequest handles CORS, health, 401 unauth, 413 oversized, chat, and bulk CSV extract', async () => {
  const env = {
    GEMINI_API_KEY: 'secret-test-key',
    FIREBASE_PROJECT_ID: 'naurangia-bazaar-new',
    GEMINI_MODEL: 'gemini-3.5-flash-lite',
    ALLOWED_ORIGIN: '*',
    MAX_PAYLOAD_BYTES: '1048576',
  };

  // 1. OPTIONS CORS preflight
  const optRes = await handleWorkerRequest(
    new Request('https://ai.worker.test/chat', { method: 'OPTIONS' }),
    env,
  );
  assert.equal(optRes.status, 204);
  assert.equal(optRes.headers.get('Access-Control-Allow-Origin'), '*');

  // 2. GET /health
  const healthRes = await handleWorkerRequest(
    new Request('https://ai.worker.test/health', { method: 'GET' }),
    env,
  );
  assert.equal(healthRes.status, 200);
  const healthJson = await healthRes.json();
  assert.equal(healthJson.ok, true);
  assert.equal(healthJson.projectId, 'naurangia-bazaar-new');
  assert.equal(healthJson.model, 'gemini-3.5-flash-lite');
  assert.equal(healthJson.GEMINI_API_KEY, undefined);

  // 3. Unauthenticated request -> 401
  const unauthRes = await handleWorkerRequest(
    new Request('https://ai.worker.test/chat', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: 'Aata 5kg 245' }),
    }),
    env,
  );
  assert.equal(unauthRes.status, 401);

  // 4. Oversized payload -> 413
  const bigBody = JSON.stringify({ message: 'x'.repeat(1_100_000) });
  const bigRes = await handleWorkerRequest(
    new Request('https://ai.worker.test/chat', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer fake-jwt',
        'Content-Type': 'application/json',
      },
      body: bigBody,
    }),
    env,
  );
  assert.equal(bigRes.status, 413);

  // 5. Authenticated /chat calls Gemini REST API and returns structured products
  let capturedGeminiApiKey = '';
  const mockFetch = async (url, init) => {
    const urlStr = String(url);
    if (urlStr.includes('generativelanguage.googleapis.com')) {
      capturedGeminiApiKey = init?.headers?.['x-goog-api-key'] ?? '';
      return new Response(
        JSON.stringify({
          candidates: [
            {
              content: {
                parts: [
                  {
                    text: JSON.stringify({
                      replyEn: 'Found 1 product: Aashirvaad Shudh Atta 5 kg at ₹245.',
                      replyHi: '1 उत्पाद मिला: आशीर्वाद शुद्ध आटा 5 किलो ₹245।',
                      extractedProducts: [
                        {
                          name: 'Shudh Chakki Atta',
                          nameHi: 'शुद्ध चक्की आटा',
                          brand: 'Aashirvaad',
                          suggestedCategoryId: 'cat-grocery',
                          suggestedCategoryName: 'Grocery',
                          categoryConfidence: 0.95,
                          price: 245,
                          mrp: 280,
                          quantity: 5,
                          unit: 'kg',
                          availableStockCount: 20,
                          stockStatus: 'in_stock',
                          description: '5kg whole wheat chakki atta pack',
                          matchedImageFileName: '',
                          confidence: 0.94,
                          rawTextSnippet: 'Aashirvaad aata 5kg 245 rupay',
                          missingFields: [],
                        },
                      ],
                    }),
                  },
                ],
              },
            },
          ],
          usageMetadata: { totalTokenCount: 210 },
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    }
    throw new Error(`Unexpected fetch: ${urlStr}`);
  };

  const mockVerifyToken = async () => ({
    uid: 'seller-1',
    email: 'seller1@shop.in',
    emailVerified: true,
    claims: {},
  });
  const mockVerifyCaller = async () => ({
    uid: 'seller-1',
    role: 'seller',
    shopId: 'shop-1',
    shopName: 'Gupta Kirana',
    isAuthorized: true,
    aiEnabled: true,
  });

  const chatRes = await handleWorkerRequest(
    new Request('https://ai.worker.test/chat', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer valid-token',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: 'Aashirvaad aata 5kg 245 rupay',
        categories: [{ categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना' }],
      }),
    }),
    env,
    {
      fetchImpl: mockFetch,
      verifyTokenFn: mockVerifyToken,
      verifyCallerFn: mockVerifyCaller,
    },
  );
  assert.equal(chatRes.status, 200);
  assert.equal(capturedGeminiApiKey, 'secret-test-key');
  const chatJson = await chatRes.json();
  assert.equal(chatJson.ok, true);
  assert.equal(chatJson.extractedCount, 1);
  assert.equal(chatJson.extractedProducts[0].brand, 'Aashirvaad');
  assert.equal(chatJson.extractedProducts[0].price, 245);
  assert.equal(chatJson.extractedProducts[0].unit, 'kg');

  // 6. Authenticated /extract with CSV
  const csvB64 = Buffer.from('name,brand,price,qty,unit\nTata Salt,Tata,28,1,kg\n', 'utf8').toString('base64');
  const extractFetch = async (url) => {
    if (String(url).includes('generativelanguage.googleapis.com')) {
      return new Response(
        JSON.stringify({
          candidates: [
            {
              content: {
                parts: [
                  {
                    text: JSON.stringify({
                      products: [
                        {
                          name: 'Tata Salt',
                          nameHi: 'टाटा नमक',
                          brand: 'Tata',
                          suggestedCategoryId: 'cat-grocery',
                          suggestedCategoryName: 'Grocery',
                          price: 28,
                          mrp: 30,
                          quantity: 1,
                          unit: 'kg',
                          description: 'Iodized Salt 1kg pack',
                          matchedImageFileName: '',
                          confidence: 0.96,
                        },
                      ],
                      warnings: [],
                    }),
                  },
                ],
              },
            },
          ],
          usageMetadata: { totalTokenCount: 150 },
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    }
    throw new Error(`Unexpected fetch: ${url}`);
  };

  const extractRes = await handleWorkerRequest(
    new Request('https://ai.worker.test/extract', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer valid-token',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        files: [
          {
            fileName: 'catalog.csv',
            claimedMimeType: 'text/csv',
            base64Content: csvB64,
          },
        ],
        categories: [{ categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना' }],
      }),
    }),
    env,
    {
      fetchImpl: extractFetch,
      verifyTokenFn: mockVerifyToken,
      verifyCallerFn: mockVerifyCaller,
    },
  );
  assert.equal(extractRes.status, 200);
  const extractJson = await extractRes.json();
  assert.equal(extractJson.ok, true);
  assert.equal(extractJson.sourceType, 'csv');
  assert.equal(extractJson.extractedProducts.length, 1);
  assert.equal(extractJson.extractedProducts[0].name, 'Tata Salt');
});
