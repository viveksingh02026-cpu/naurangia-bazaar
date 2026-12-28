const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  ref,
  uploadBytes,
  getBytes,
  deleteObject,
  listAll,
} = require('firebase/storage');

const PROJECT_ID = 'naurangia-bazaar-new';
const ADMIN_EMAIL = 'viveksingh02026@gmail.com';
const STORAGE_RULES_PATH = path.resolve(__dirname, '../../storage.rules');
const HAS_STORAGE_EMULATOR = Boolean(process.env.FIREBASE_STORAGE_EMULATOR_HOST);

let testEnv;

function parseHostPort(raw) {
  if (!raw) return { host: '127.0.0.1', port: 9199 };
  const [host, portStr] = raw.split(':');
  return { host: host || '127.0.0.1', port: Number(portStr || 9199) };
}

(HAS_STORAGE_EMULATOR ? describe : describe.skip)(
  'Naurangia Bazaar Storage Security Rules',
  () => {
    beforeAll(async () => {
      const { host, port } = parseHostPort(
        process.env.FIREBASE_STORAGE_EMULATOR_HOST,
      );
      testEnv = await initializeTestEnvironment({
        projectId: PROJECT_ID,
        storage: {
          host,
          port,
          rules: fs.readFileSync(STORAGE_RULES_PATH, 'utf8'),
        },
      });
    });

    beforeEach(async () => {
      await testEnv.clearStorage();
      await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const storage = ctx.storage();
        await uploadBytes(
          ref(storage, 'shops/shopA/products/prod1/main.webp'),
          new Uint8Array([1, 2, 3, 4]),
          { contentType: 'image/webp' },
        );
        await uploadBytes(
          ref(storage, 'shops/shopA/imports/job1/enhanced-images/item1/clean.webp'),
          new Uint8Array([5, 6, 7]),
          { contentType: 'image/webp' },
        );
        await uploadBytes(
          ref(storage, 'shops/shopA/imports/job1/original-images/item1/orig.jpg'),
          new Uint8Array([0xff, 0xd8, 0xff]),
          {
            contentType: 'image/jpeg',
            customMetadata: { sellerUid: 'seller-a-uid', shopId: 'shopA' },
          },
        );
      });
    });

    afterAll(async () => {
      if (testEnv) {
        await testEnv.cleanup();
      }
    });

    test('approved seller can upload valid CSV & original image to own shop, cannot overwrite/delete or upload to other shop', async () => {
      const sellerA = testEnv.authenticatedContext('seller-a-uid', {
        email: 'sellera@shop.in',
        email_verified: true,
        role: 'seller',
        shopId: 'shopA',
        sellerApproved: true,
        active: true,
      });

      const rawCsvRef = ref(
        sellerA.storage(),
        'shops/shopA/imports/job2/raw/catalog.csv',
      );
      await assertSucceeds(
        uploadBytes(rawCsvRef, new Uint8Array([65, 66, 67]), {
          contentType: 'text/csv',
          customMetadata: {
            sellerUid: 'seller-a-uid',
            shopId: 'shopA',
            jobId: 'job2',
          },
        }),
      );

      // Overwrite & delete blocked (write-once forensic audit integrity)
      await assertFails(
        uploadBytes(rawCsvRef, new Uint8Array([68, 69]), {
          contentType: 'text/csv',
          customMetadata: {
            sellerUid: 'seller-a-uid',
            shopId: 'shopA',
            jobId: 'job2',
          },
        }),
      );
      await assertFails(deleteObject(rawCsvRef));

      // Seller cannot inject unauthorized customMetadata keys, spoof sellerUid, or omit metadata.
      // Note: firebase-tools Storage Emulator extracts & deletes `firebaseStorageDownloadTokens`
      // from `customMetadata` in StoredFileMetadata prior to Rules evaluation (`metadata.js:115`),
      // whereas storage.rules still enforces `!('firebaseStorageDownloadTokens' in request.resource.metadata)`
      // alongside `keys().hasOnly(...)` for production Cloud Storage defense-in-depth.
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/imports/job2/raw/extra_meta.csv'),
          new Uint8Array([65, 66]),
          {
            contentType: 'text/csv',
            customMetadata: {
              sellerUid: 'seller-a-uid',
              shopId: 'shopA',
              jobId: 'job2',
              extraUnauthorizedKey: 'evil-value',
            },
          },
        ),
      );
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/imports/job2/raw/spoof_uid.csv'),
          new Uint8Array([65, 66]),
          {
            contentType: 'text/csv',
            customMetadata: {
              sellerUid: 'other-seller-uid',
              shopId: 'shopA',
              jobId: 'job2',
            },
          },
        ),
      );
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/imports/job2/raw/no_meta.csv'),
          new Uint8Array([65, 66]),
          { contentType: 'text/csv' },
        ),
      );

      // Cannot overwrite immutable original image
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/imports/job1/original-images/item1/orig.jpg'),
          new Uint8Array([1, 2, 3]),
          {
            contentType: 'image/jpeg',
            customMetadata: { sellerUid: 'seller-a-uid', shopId: 'shopA' },
          },
        ),
      );

      // Disallowed contentType (.html/.exe) rejected
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/imports/job2/raw/evil.html'),
          new Uint8Array([60, 104, 116]),
          {
            contentType: 'text/html',
            customMetadata: { sellerUid: 'seller-a-uid', shopId: 'shopA' },
          },
        ),
      );

      // Cross-shop upload & read denied
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopB/imports/job9/raw/hack.csv'),
          new Uint8Array([65, 66]),
          {
            contentType: 'text/csv',
            customMetadata: { sellerUid: 'seller-a-uid', shopId: 'shopB' },
          },
        ),
      );
      await assertFails(
        getBytes(
          ref(
            testEnv.authenticatedContext('seller-b-uid', {
              role: 'seller',
              shopId: 'shopB',
              sellerApproved: true,
              active: true,
            }).storage(),
            'shops/shopA/imports/job1/enhanced-images/item1/clean.webp',
          ),
        ),
      );
    });

    test('client sellers/customers cannot write enhanced-images or public products directly; public can get published product images', async () => {
      const sellerA = testEnv.authenticatedContext('seller-a-uid', {
        role: 'seller',
        shopId: 'shopA',
        sellerApproved: true,
        active: true,
      });
      const cust = testEnv.authenticatedContext('cust-1', {
        role: 'customer',
        active: true,
      });
      const unauth = testEnv.unauthenticatedContext();

      // Seller cannot bypass backend to write enhanced or published product images
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/imports/job1/enhanced-images/item1/spoof.webp'),
          new Uint8Array([1, 2]),
          { contentType: 'image/webp' },
        ),
      );
      await assertFails(
        uploadBytes(
          ref(sellerA.storage(), 'shops/shopA/products/p1/spoof.webp'),
          new Uint8Array([1, 2]),
          { contentType: 'image/webp' },
        ),
      );

      // Seller CAN read own enhanced preview image; customer CANNOT read unpublished draft
      await assertSucceeds(
        getBytes(
          ref(
            sellerA.storage(),
            'shops/shopA/imports/job1/enhanced-images/item1/clean.webp',
          ),
        ),
      );
      await assertFails(
        getBytes(
          ref(
            cust.storage(),
            'shops/shopA/imports/job1/enhanced-images/item1/clean.webp',
          ),
        ),
      );

      // Public/unauth CAN get published product image, CANNOT list directory
      await assertSucceeds(
        getBytes(
          ref(unauth.storage(), 'shops/shopA/products/prod1/main.webp'),
        ),
      );
      await assertFails(
        listAll(ref(unauth.storage(), 'shops/shopA/products/prod1')),
      );
      await assertSucceeds(
        listAll(ref(sellerA.storage(), 'shops/shopA/products/prod1')),
      );

      // Verified admin CAN read seller import images
      const admin = testEnv.authenticatedContext('admin-uid', {
        email: ADMIN_EMAIL,
        email_verified: true,
      });
      await assertSucceeds(
        getBytes(
          ref(
            admin.storage(),
            'shops/shopA/imports/job1/original-images/item1/orig.jpg',
          ),
        ),
      );
    });
  },
);
