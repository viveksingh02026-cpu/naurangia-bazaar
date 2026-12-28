const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  serverTimestamp,
} = require('firebase/firestore');

const PROJECT_ID = 'naurangia-bazaar-new';
const RULES_PATH = path.resolve(__dirname, '../../firestore.rules');

let testEnv;

function validMedia(overrides = {}) {
  return {
    mediaId: 'prod_p1_0',
    shopId: 'shopA',
    targetType: 'product_photo',
    targetId: 'p1',
    fullDataUri: 'data:image/jpeg;base64,' + 'A'.repeat(120),
    thumbDataUri: 'data:image/jpeg;base64,' + 'B'.repeat(40),
    fullBytes: 90,
    thumbBytes: 30,
    mimeType: 'image/jpeg',
    isDeleted: false,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

beforeAll(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(RULES_PATH, 'utf8'),
    },
  });
});

afterAll(async () => {
  if (testEnv) await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'shops/shopA'), {
      shopId: 'shopA',
      name: 'Shop A',
      ownerName: 'Seller A',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Naurangia',
      isOpen: true,
      isApproved: true,
      isActive: true,
      sellerUid: 'seller-a-uid',
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'shops/shopB'), {
      shopId: 'shopB',
      name: 'Shop B',
      ownerName: 'Seller B',
      phone: '9876543211',
      whatsapp: '9876543211',
      address: 'Baluar',
      isOpen: true,
      isApproved: true,
      isActive: true,
      sellerUid: 'seller-b-uid',
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/seller-a-uid'), {
      uid: 'seller-a-uid',
      email: 'sellera@shop.in',
      displayName: 'Seller A',
      phone: '9876543210',
      role: 'seller',
      shopId: 'shopA',
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/admin-uid'), {
      uid: 'admin-uid',
      email: 'admin@naurangiabazaar.in',
      displayName: 'Admin',
      phone: '9876500000',
      role: 'admin',
      shopId: null,
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'products/p1'), {
      productId: 'p1',
      shopId: 'shopA',
      name: 'Sugar',
      brand: 'Dhampur',
      categoryId: 'cat-grocery',
      price: 45,
      quantity: 1,
      unit: 'kg',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      approvalStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
  });
});

describe('media/{mediaId} security rules', () => {
  test('enforces size limits, seller shopId scoping, soft-delete only, and blocks public read', async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const custDb = testEnv
      .authenticatedContext('cust-uid', { email: 'cust@gmail.com', email_verified: true })
      .firestore();
    const sellerADb = testEnv
      .authenticatedContext('seller-a-uid', { email: 'sellera@shop.in', email_verified: true })
      .firestore();
    const adminDb = testEnv
      .authenticatedContext('admin-uid', { email: 'admin@naurangiabazaar.in', email_verified: true })
      .firestore();

    // Seller A creates valid media for shopA.
    await assertSucceeds(setDoc(doc(sellerADb, 'media/prod_p1_0'), validMedia()));

    // Public and customer CANNOT read media directly from Firestore (served via Cloudflare).
    await assertFails(getDoc(doc(anonDb, 'media/prod_p1_0')));
    await assertFails(getDoc(doc(custDb, 'media/prod_p1_0')));

    // Seller A CAN read own media and check non-existent media docs; CANNOT write shopB media or banner targetType.
    await assertSucceeds(getDoc(doc(sellerADb, 'media/prod_p1_0')));
    const missingMediaSnap = await assertSucceeds(getDoc(doc(sellerADb, 'media/prod_nonexistent_0')));
    expect(missingMediaSnap.exists()).toBe(false);
    await assertFails(getDoc(doc(anonDb, 'media/prod_nonexistent_0')));
    await assertFails(getDoc(doc(custDb, 'media/prod_nonexistent_0')));
    await assertFails(
      setDoc(
        doc(sellerADb, 'media/prod_b_0'),
        validMedia({ mediaId: 'prod_b_0', shopId: 'shopB' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(sellerADb, 'media/banner_1'),
        validMedia({ mediaId: 'banner_1', targetType: 'banner' }),
      ),
    );

    // Oversized full (>100 KB) and oversized thumb (>10 KB) MUST fail.
    await assertFails(
      setDoc(
        doc(sellerADb, 'media/big_full'),
        validMedia({ mediaId: 'big_full', fullBytes: 102401 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(sellerADb, 'media/big_thumb'),
        validMedia({ mediaId: 'big_thumb', thumbBytes: 10241 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(sellerADb, 'media/big_thumb_uri'),
        validMedia({
          mediaId: 'big_thumb_uri',
          thumbDataUri: 'data:image/jpeg;base64,' + 'B'.repeat(13700),
        }),
      ),
    );

    // Seller A can soft-delete (isDeleted: true) but CANNOT hard-delete or reassign shopId.
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'media/prod_p1_0'), {
        isDeleted: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'media/prod_p1_0'), {
        shopId: 'shopB',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(sellerADb, 'media/prod_p1_0')));

    // Admin can create banner/category media with __admin__ shopId and shop_logo/shop_poster media.
    await assertSucceeds(
      setDoc(
        doc(adminDb, 'media/banner_1'),
        validMedia({ mediaId: 'banner_1', shopId: '__admin__', targetType: 'banner', targetId: 'b1' }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(adminDb, 'media/cat_cat1_0'),
        validMedia({ mediaId: 'cat_cat1_0', shopId: '__admin__', targetType: 'category', targetId: 'cat1' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(sellerADb, 'media/cat_cat_seller'),
        validMedia({ mediaId: 'cat_cat_seller', shopId: 'shopA', targetType: 'category', targetId: 'cat1' }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(adminDb, 'media/shop_shopA_logo'),
        validMedia({ mediaId: 'shop_shopA_logo', shopId: 'shopA', targetType: 'shop_logo', targetId: 'shopA' }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(adminDb, 'media/shop_shopA_poster'),
        validMedia({ mediaId: 'shop_shopA_poster', shopId: 'shopA', targetType: 'shop_poster', targetId: 'shopA' }),
      ),
    );

    // Seller update MUST fail if sellerOwnsMediaTarget is violated:
    // (a) target product belongs to another shop
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'products/pB1'), {
        productId: 'pB1',
        shopId: 'shopB',
        name: 'Foreign Sugar',
        brand: 'Dhampur',
        categoryId: 'cat-grocery',
        price: 46,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: '',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(
        doc(db, 'media/prod_foreign'),
        validMedia({
          mediaId: 'prod_foreign',
          shopId: 'shopA',
          targetType: 'product_photo',
          targetId: 'pB1',
        }),
      );
    });
    await assertFails(
      updateDoc(doc(sellerADb, 'media/prod_foreign'), {
        isDeleted: true,
        updatedAt: serverTimestamp(),
      }),
    );

    // (b) target product was deleted
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await deleteDoc(doc(ctx.firestore(), 'products/p1'));
    });
    await assertFails(
      updateDoc(doc(sellerADb, 'media/prod_p1_0'), {
        isDeleted: false,
        updatedAt: serverTimestamp(),
      }),
    );
  });
});
