const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  collection,
  query,
  where,
  orderBy,
  serverTimestamp,
} = require('firebase/firestore');

const PROJECT_ID = 'gentle-seat-dlcf1';
const ADMIN_EMAIL = 'viveksingh02026@gmail.com';
const RULES_PATH = path.resolve(__dirname, '../../firestore.rules');

let testEnv;

function adminContext() {
  return testEnv.authenticatedContext('admin-uid', {
    email: ADMIN_EMAIL,
    email_verified: true,
  });
}

function unverifiedAdminEmailContext() {
  return testEnv.authenticatedContext('fake-admin-uid', {
    email: ADMIN_EMAIL,
    email_verified: false,
  });
}

function sellerContext(uid = 'seller-a-uid', email = 'sellera@shop.in') {
  return testEnv.authenticatedContext(uid, {
    email,
    email_verified: true,
  });
}

function customerContext(uid = 'cust-uid', email = 'customer@gmail.com') {
  return testEnv.authenticatedContext(uid, {
    email,
    email_verified: true,
  });
}

async function seedBaseData() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'shops/shopA'), {
      shopId: 'shopA',
      name: 'Sharma Kirana Store',
      nameHi: 'शर्मा किराना स्टोर',
      ownerName: 'Ramesh Sharma',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Main Chauraha, Naurangia',
      landmark: 'Near Bus Stand',
      description: 'Groceries and essentials',
      openingHours: '08:00 AM - 09:00 PM',
      imageUrl: '',
      isOpen: true,
      isApproved: true,
      isActive: true,
      sellerUid: 'seller-a-uid',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'shops/shopB'), {
      shopId: 'shopB',
      name: 'Verma General Store',
      ownerName: 'Suresh Verma',
      phone: '9876543211',
      whatsapp: '9876543211',
      address: 'Station Road, Naurangia',
      isOpen: true,
      isApproved: true,
      isActive: true,
      sellerUid: 'seller-b-uid',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'shops/shopHidden'), {
      shopId: 'shopHidden',
      name: 'Pending Store',
      ownerName: 'Pending Owner',
      phone: '9876543212',
      whatsapp: '',
      address: 'Naurangia',
      isOpen: true,
      isApproved: false,
      isActive: true,
      sellerUid: null,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'users/seller-a-uid'), {
      uid: 'seller-a-uid',
      email: 'sellera@shop.in',
      displayName: 'Ramesh Sharma',
      phone: '9876543210',
      role: 'seller',
      shopId: 'shopA',
      isActive: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/displaced-seller-uid'), {
      uid: 'displaced-seller-uid',
      email: 'displaced@shop.in',
      displayName: 'Old Seller',
      phone: '9876543298',
      role: 'seller',
      shopId: 'shopA',
      isActive: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/seller-suspended-uid'), {
      uid: 'seller-suspended-uid',
      email: 'suspended@shop.in',
      displayName: 'Suspended Seller',
      phone: '9876543299',
      role: 'seller',
      shopId: 'shopA',
      isActive: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'categories/cat-grocery'), {
      categoryId: 'cat-grocery',
      nameEn: 'Grocery',
      nameHi: 'किराना',
      iconKey: 'grocery',
      sortOrder: 1,
      isActive: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'categories/cat-hidden'), {
      categoryId: 'cat-hidden',
      nameEn: 'Hidden Category',
      nameHi: 'छिपा हुआ',
      iconKey: 'category',
      sortOrder: 99,
      isActive: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'products/prodA1'), {
      productId: 'prodA1',
      shopId: 'shopA',
      name: 'Mustard Oil',
      brand: 'Fortune',
      categoryId: 'cat-grocery',
      price: 145,
      quantity: 1,
      unit: 'litre',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'products/prodB1'), {
      productId: 'prodB1',
      shopId: 'shopB',
      name: 'Mustard Oil',
      brand: 'Fortune',
      categoryId: 'cat-grocery',
      price: 142,
      quantity: 1,
      unit: 'litre',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'products/prodHidden'), {
      productId: 'prodHidden',
      shopId: 'shopB',
      name: 'Draft Item',
      brand: 'Test',
      categoryId: 'cat-grocery',
      price: 50,
      quantity: 1,
      unit: 'pcs',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: false,
      isModeratedBlocked: false,
      shopPublic: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'products/prodUnapprovedShop'), {
      productId: 'prodUnapprovedShop',
      shopId: 'shopHidden',
      name: 'Hidden Shop Item',
      brand: 'Test',
      categoryId: 'cat-grocery',
      price: 55,
      quantity: 1,
      unit: 'pcs',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'settings/public'), {
      marketName: 'NAURANGIA BAZAAR',
      tagline: 'Your Local Market, Now Digital.',
      supportPhone: '9876500000',
      supportWhatsapp: '9876500000',
      maintenanceMode: false,
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'auditLogs/logA1'), {
      logId: 'logA1',
      actorUid: 'seller-a-uid',
      actorRole: 'seller',
      action: 'price_update',
      entityType: 'product',
      entityId: 'prodA1',
      shopId: 'shopA',
      productId: 'prodA1',
      summary: 'Updated Mustard Oil price',
      timestamp: serverTimestamp(),
    });
  });
}

beforeAll(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(RULES_PATH, 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seedBaseData();
});

afterAll(async () => {
  await testEnv.cleanup();
});

describe('Naurangia Bazaar Firestore Security Rules', () => {
  test('Public customers get read-only access to active approved catalog only', async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();

    await assertSucceeds(getDoc(doc(anonDb, 'shops/shopA')));
    await assertFails(getDoc(doc(anonDb, 'shops/shopHidden')));
    await assertSucceeds(
      getDocs(
        query(
          collection(anonDb, 'shops'),
          where('isApproved', '==', true),
          where('isActive', '==', true),
          orderBy('name'),
        ),
      ),
    );

    await assertSucceeds(getDoc(doc(anonDb, 'products/prodA1')));
    await assertFails(getDoc(doc(anonDb, 'products/prodHidden')));
    await assertFails(getDoc(doc(anonDb, 'products/prodUnapprovedShop')));

    // Exact query used by FirestoreProductRepository.watchPublicProducts().
    await assertSucceeds(
      getDocs(
        query(
          collection(anonDb, 'products'),
          where('isActive', '==', true),
          where('isModeratedBlocked', '==', false),
          where('shopPublic', '==', true),
          orderBy('updatedAt', 'desc'),
        ),
      ),
    );

    await assertSucceeds(getDoc(doc(anonDb, 'categories/cat-grocery')));
    await assertFails(getDoc(doc(anonDb, 'categories/cat-hidden')));
    await assertSucceeds(getDoc(doc(anonDb, 'settings/public')));

    // Private PII and auditLogs must be denied publicly.
    await assertFails(getDoc(doc(anonDb, 'users/seller-a-uid')));
    await assertFails(getDocs(collection(anonDb, 'users')));
    await assertFails(getDoc(doc(anonDb, 'auditLogs/logA1')));

    // No public writes anywhere.
    await assertFails(
      setDoc(doc(anonDb, 'shops/hacked'), {
        shopId: 'hacked',
        name: 'Hacked',
      }),
    );
    await assertFails(
      setDoc(doc(anonDb, 'products/hacked'), {
        productId: 'hacked',
        shopId: 'shopA',
        name: 'Hacked',
      }),
    );
    await assertFails(
      setDoc(doc(anonDb, 'unknown/doc1'), { hello: 'world' }),
    );
  });

  test('Blocks self-admin registration, unverified admin emails, seller role escalation, and displaced sellers', async () => {
    const custDb = customerContext().firestore();
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid'), {
        uid: 'cust-uid',
        email: 'customer@gmail.com',
        displayName: 'Attacker',
        phone: '9999999999',
        role: 'admin',
        shopId: null,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    const unverifiedAdminDb = unverifiedAdminEmailContext().firestore();
    await assertFails(
      setDoc(doc(unverifiedAdminDb, 'categories/cat-evil'), {
        categoryId: 'cat-evil',
        nameEn: 'Evil',
        nameHi: 'Evil',
        iconKey: 'category',
        sortOrder: 1,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller cannot modify their own role, shopId, or isActive.
    const sellerADb = sellerContext().firestore();
    await assertFails(
      updateDoc(doc(sellerADb, 'users/seller-a-uid'), {
        role: 'admin',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'users/seller-a-uid'), {
        shopId: 'shopB',
        updatedAt: serverTimestamp(),
      }),
    );

    // Displaced seller (even if users doc still holds shopA) cannot read auditLogs or edit shopA.
    const displacedDb = sellerContext(
      'displaced-seller-uid',
      'displaced@shop.in',
    ).firestore();
    await assertFails(getDoc(doc(displacedDb, 'auditLogs/logA1')));
    await assertFails(
      getDocs(
        query(collection(displacedDb, 'auditLogs'), where('shopId', '==', 'shopA')),
      ),
    );
    await assertFails(
      updateDoc(doc(displacedDb, 'shops/shopA'), {
        isOpen: false,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Admin can create shops, verified sellers, categories, settings, and moderate products', async () => {
    const admDb = adminContext().firestore();

    await assertSucceeds(
      setDoc(doc(admDb, 'shops/shopNew'), {
        shopId: 'shopNew',
        name: 'Kisan Beej Bhandar',
        nameHi: 'किसान बीज भंडार',
        ownerName: 'Mahesh Yadav',
        phone: '9876501111',
        whatsapp: '9876501111',
        address: 'Naurangia Chauraha',
        isOpen: true,
        isApproved: true,
        isActive: true,
        sellerUid: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    await assertSucceeds(
      setDoc(doc(admDb, 'users/seller-new-uid'), {
        uid: 'seller-new-uid',
        email: 'mahesh@shop.in',
        displayName: 'Mahesh Yadav',
        phone: '9876501111',
        role: 'seller',
        shopId: 'shopNew',
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller without shopId must be rejected by rules.
    await assertFails(
      setDoc(doc(admDb, 'users/seller-bad-uid'), {
        uid: 'seller-bad-uid',
        email: 'bad@shop.in',
        displayName: 'Bad Seller',
        phone: '9876501112',
        role: 'seller',
        shopId: null,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    await assertSucceeds(
      updateDoc(doc(admDb, 'products/prodA1'), {
        isActive: false,
        isModeratedBlocked: true,
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller cannot re-enable a product that Admin blocked via moderation.
    const sellerADb = sellerContext().firestore();
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        isActive: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        isActive: true,
        isModeratedBlocked: false,
        updatedAt: serverTimestamp(),
      }),
    );

    // Non-existent doc read for admin resolves cleanly (not permission-denied).
    await assertSucceeds(getDoc(doc(admDb, 'shops/doesNotExist')));
    await assertSucceeds(getDoc(doc(admDb, 'products/doesNotExist')));

    await assertSucceeds(
      setDoc(doc(admDb, 'settings/public'), {
        marketName: 'NAURANGIA BAZAAR',
        tagline: 'Your Local Market, Now Digital.',
        supportPhone: '9876500000',
        supportWhatsapp: '9876500000',
        noticeBannerEn: 'Sunday market open!',
        noticeBannerHi: 'रविवार को बाजार खुला है!',
        maintenanceMode: false,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Seller can edit only own permitted shop fields and own shop products with field validation', async () => {
    const sellerADb = sellerContext().firestore();

    // Seller can query their own shop products (matches watchShopProducts).
    await assertSucceeds(
      getDocs(
        query(
          collection(sellerADb, 'products'),
          where('shopId', '==', 'shopA'),
          orderBy('updatedAt', 'desc'),
        ),
      ),
    );

    // Permitted shop fields including shop imageUrl & posterUrl succeed.
    const validLogoDataUri = 'data:image/jpeg;base64,' + 'A'.repeat(256);
    const validPosterDataUri = 'data:image/jpeg;base64,' + 'B'.repeat(200000);
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        phone: '9876543219',
        openingHours: '07:00 AM - 10:00 PM',
        imageUrl: validLogoDataUri,
        posterUrl: validPosterDataUri,
        isOpen: false,
        updatedAt: serverTimestamp(),
      }),
    );

    // Unsafe SVG data URI or oversized poster fails validation.
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        posterUrl: 'data:image/svg+xml;base64,PHN2Zz48L3N2Zz4=',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        posterUrl: 'data:image/jpeg;base64,' + 'C'.repeat(290000),
        updatedAt: serverTimestamp(),
      }),
    );

    // Admin-only shop fields fail for seller.
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        isApproved: false,
        updatedAt: serverTimestamp(),
      }),
    );

    // Cross-shop shop update fails.
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopB'), {
        isOpen: false,
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller creates valid product with compressed JPEG data URI for own shopA.
    await assertSucceeds(
      setDoc(doc(sellerADb, 'products/prodA2'), {
        productId: 'prodA2',
        shopId: 'shopA',
        name: 'Toor Dal',
        brand: 'Tata Sampann',
        categoryId: 'cat-grocery',
        price: 165,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: validLogoDataUri,
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Oversized or unsafe product data URI fails validation.
    await assertFails(
      setDoc(doc(sellerADb, 'products/prodUnsafeImg'), {
        productId: 'prodUnsafeImg',
        shopId: 'shopA',
        name: 'Unsafe Dal',
        brand: 'Tata',
        categoryId: 'cat-grocery',
        price: 100,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: 'data:text/html;base64,PGh0bWw+',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Negative price or unsupported unit fails validation.
    await assertFails(
      setDoc(doc(sellerADb, 'products/prodBadPrice'), {
        productId: 'prodBadPrice',
        shopId: 'shopA',
        name: 'Sugar',
        brand: 'Local',
        categoryId: 'cat-grocery',
        price: -10,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: '',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(sellerADb, 'products/prodBadUnit'), {
        productId: 'prodBadUnit',
        shopId: 'shopA',
        name: 'Sugar',
        brand: 'Local',
        categoryId: 'cat-grocery',
        price: 45,
        quantity: 1,
        unit: 'quintal',
        stockStatus: 'in_stock',
        imageUrl: '',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Cross-shop product creation/update and deletion fail.
    await assertFails(
      setDoc(doc(sellerADb, 'products/prodCross'), {
        productId: 'prodCross',
        shopId: 'shopB',
        name: 'Sugar',
        brand: 'Local',
        categoryId: 'cat-grocery',
        price: 45,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: '',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodB1'), {
        price: 999,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(sellerADb, 'products/prodA1')));

    // Suspended seller is blocked completely.
    const suspendedDb = sellerContext(
      'seller-suspended-uid',
      'suspended@shop.in',
    ).firestore();
    await assertFails(
      updateDoc(doc(suspendedDb, 'products/prodA1'), {
        price: 150,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('AuditLogs are append-only, action-validated, and scoped by shopId for sellers', async () => {
    const sellerADb = sellerContext().firestore();
    await assertSucceeds(
      getDocs(
        query(
          collection(sellerADb, 'auditLogs'),
          where('shopId', '==', 'shopA'),
          orderBy('timestamp', 'desc'),
        ),
      ),
    );
    await assertSucceeds(
      setDoc(doc(sellerADb, 'auditLogs/logA2'), {
        logId: 'logA2',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'price_update',
        entityType: 'product',
        entityId: 'prodA1',
        shopId: 'shopA',
        productId: 'prodA1',
        summary: 'Seller price adjustment',
        timestamp: serverTimestamp(),
      }),
    );

    // Arbitrary action or foreign productId must be rejected.
    await assertFails(
      setDoc(doc(sellerADb, 'auditLogs/logBadAction'), {
        logId: 'logBadAction',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'admin_override',
        entityType: 'product',
        entityId: 'prodA1',
        shopId: 'shopA',
        productId: 'prodA1',
        summary: 'Spoofed action',
        timestamp: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(sellerADb, 'auditLogs/logForeignProd'), {
        logId: 'logForeignProd',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'price_update',
        entityType: 'product',
        entityId: 'prodB1',
        shopId: 'shopA',
        productId: 'prodB1',
        summary: 'Foreign product reference',
        timestamp: serverTimestamp(),
      }),
    );

    // Cannot modify or delete audit logs, and cannot forge another shop's log.
    await assertFails(
      updateDoc(doc(sellerADb, 'auditLogs/logA1'), { summary: 'Tampered' }),
    );
    await assertFails(deleteDoc(doc(sellerADb, 'auditLogs/logA1')));
    await assertFails(
      setDoc(doc(sellerADb, 'auditLogs/logB1'), {
        logId: 'logB1',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'price_update',
        entityType: 'product',
        entityId: 'prodB1',
        shopId: 'shopB',
        productId: 'prodB1',
        summary: 'Cross-shop forged log',
        timestamp: serverTimestamp(),
      }),
    );
  });

  test('Customers can self-register only as customer and strictly manage own basket', async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const custDb = customerContext('cust-uid', 'customer@gmail.com').firestore();
    const otherCustDb = customerContext('cust-2-uid', 'other@gmail.com').firestore();

    // Self-registration as seller must fail; self-registration as customer succeeds.
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid'), {
        uid: 'cust-uid',
        email: 'customer@gmail.com',
        displayName: 'Customer Pretending Seller',
        phone: '9876543210',
        role: 'seller',
        shopId: 'shopA',
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid'), {
        uid: 'cust-uid',
        email: 'wrong@gmail.com',
        displayName: 'Forged Email',
        phone: '9876543210',
        role: 'customer',
        shopId: null,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      setDoc(doc(custDb, 'users/cust-uid'), {
        uid: 'cust-uid',
        email: 'customer@gmail.com',
        displayName: 'Ananya Verma',
        phone: '9876543215',
        role: 'customer',
        shopId: null,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Customer can update displayName/phone only, not role/isActive/shopId.
    await assertSucceeds(
      updateDoc(doc(custDb, 'users/cust-uid'), {
        displayName: 'Ananya V.',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(custDb, 'users/cust-uid'), {
        role: 'admin',
        updatedAt: serverTimestamp(),
      }),
    );

    // Customer creates and queries own basket item for active public product.
    await assertSucceeds(
      setDoc(doc(custDb, 'users/cust-uid/basket/prodA1'), {
        productId: 'prodA1',
        shopId: 'shopA',
        quantityCount: 2,
        isChecked: false,
        note: 'Sealed pack',
        productName: 'Mustard Oil',
        productNameHi: 'सरसों का तेल',
        brand: 'Fortune',
        shopName: 'Sharma Kirana Store',
        shopNameHi: 'शर्मा किराना स्टोर',
        unitLabel: '1 Litre',
        savedPrice: 145,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(custDb, 'users/cust-uid/basket'),
          orderBy('createdAt', 'desc'),
        ),
      ),
    );
    await assertSucceeds(
      updateDoc(doc(custDb, 'users/cust-uid/basket/prodA1'), {
        quantityCount: 3,
        isChecked: true,
        updatedAt: serverTimestamp(),
      }),
    );

    // Cannot spoof shopId, add hidden/inactive product, or access another user's basket.
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid/basket/prodB1'), {
        productId: 'prodB1',
        shopId: 'shopA',
        quantityCount: 1,
        isChecked: false,
        note: '',
        productName: 'Mustard Oil',
        productNameHi: '',
        brand: 'Fortune',
        shopName: 'Sharma Kirana Store',
        shopNameHi: '',
        unitLabel: '1 Litre',
        savedPrice: 142,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid/basket/prodHidden'), {
        productId: 'prodHidden',
        shopId: 'shopB',
        quantityCount: 1,
        isChecked: false,
        note: '',
        productName: 'Draft Item',
        productNameHi: '',
        brand: 'Test',
        shopName: 'Verma General Store',
        shopNameHi: '',
        unitLabel: '1 pcs',
        savedPrice: 50,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(custDb, 'users/cust-uid/basket/prodA1'), {
        shopId: 'shopB',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(getDoc(doc(otherCustDb, 'users/cust-uid/basket/prodA1')));
    await assertFails(getDoc(doc(anonDb, 'users/cust-uid/basket/prodA1')));
    await assertFails(
      setDoc(doc(otherCustDb, 'users/cust-uid/basket/prodB1'), {
        productId: 'prodB1',
        shopId: 'shopB',
        quantityCount: 1,
        isChecked: false,
        note: '',
        productName: 'Mustard Oil',
        productNameHi: '',
        brand: 'Fortune',
        shopName: 'Verma General Store',
        shopNameHi: '',
        unitLabel: '1 Litre',
        savedPrice: 142,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Owner can delete from own basket.
    await assertSucceeds(deleteDoc(doc(custDb, 'users/cust-uid/basket/prodA1')));
  });
});
