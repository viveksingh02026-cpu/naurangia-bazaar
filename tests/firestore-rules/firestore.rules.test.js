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
  writeBatch,
  collection,
  query,
  where,
  orderBy,
  limit,
  serverTimestamp,
} = require('firebase/firestore');

const PROJECT_ID = 'naurangia-bazaar-new';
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

function subAdminContext() {
  return testEnv.authenticatedContext('subadmin-uid', {
    email: 'subadmin@naurangiabazaar.in',
    email_verified: true,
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

function buildOrderPayload({
  orderId,
  customerUid = 'cust-uid',
  customerName = 'Ananya Verma',
  shopId = 'shopA',
  shopName = 'Sharma Kirana Store',
  amount = 290,
  paymentMethod = 'cod',
  paymentStatus = 'pending',
  upiTransactionRef = '',
}) {
  return {
    orderId,
    customerUid,
    customerName,
    customerPhone: '9876543215',
    shopId,
    shopName,
    deliveryAreaId: 'naurangia',
    deliveryAreaName: 'Naurangia',
    deliveryAddress: 'Near Main Chauraha, Ward 4',
    deliveryNote: 'Call at gate',
    items: [
      {
        productId: 'prodA1',
        productName: 'Mustard Oil',
        productNameHi: 'सरसों का तेल',
        brand: 'Fortune',
        unitLabel: '1 Litre',
        quantity: 2,
        unitPrice: 145,
        mrp: 165,
        lineTotal: 290,
        imageUrl: '',
      },
    ],
    subtotalAmount: amount,
    totalSavings: 40,
    deliveryFee: 0,
    totalAmount: amount,
    status: 'placed',
    paymentMethod,
    paymentStatus,
    upiTransactionRef,
    estimatedDeliveryMinutes: 45,
    statusHistory: [
      {
        status: 'placed',
        note: 'Order placed by customer',
        updatedByUid: customerUid,
        at: '2026-12-24T12:00:00.000Z',
      },
    ],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function buildPaymentPayload({
  orderId,
  customerUid = 'cust-uid',
  shopId = 'shopA',
  amount = 290,
  method = 'cod',
  status = 'pending',
  upiTransactionRef = '',
}) {
  return {
    paymentId: orderId,
    orderId,
    customerUid,
    shopId,
    amount,
    method,
    status,
    upiTransactionRef,
    proofImageUrl: '',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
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
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'shops/shopA/private/verification'), {
      shopId: 'shopA',
      sellerUid: 'seller-a-uid',
      verificationDocs: ['data:image/jpeg;base64,' + 'A'.repeat(64)],
      rejectionReason: '',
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
      verificationStatus: 'approved',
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
      verificationStatus: 'pending',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'users/admin-uid'), {
      uid: 'admin-uid',
      email: ADMIN_EMAIL,
      displayName: 'Super Admin',
      phone: '9876500000',
      role: 'super_admin',
      shopId: null,
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/subadmin-uid'), {
      uid: 'subadmin-uid',
      email: 'subadmin@naurangiabazaar.in',
      displayName: 'Market Admin',
      phone: '9876500009',
      role: 'admin',
      shopId: null,
      isActive: true,
      verificationStatus: 'approved',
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
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/seller-b-uid'), {
      uid: 'seller-b-uid',
      email: 'sellerb@shop.in',
      displayName: 'Suresh Verma',
      phone: '9876543211',
      role: 'seller',
      shopId: 'shopB',
      isActive: true,
      verificationStatus: 'approved',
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
      verificationStatus: 'approved',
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
      verificationStatus: 'suspended',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/active-cust-uid'), {
      uid: 'active-cust-uid',
      email: 'activecust@gmail.com',
      displayName: 'Ravi Kumar',
      phone: '9876543216',
      role: 'customer',
      shopId: null,
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'areas/naurangia'), {
      areaId: 'naurangia',
      nameEn: 'Naurangia',
      nameHi: 'नौरंगिया',
      deliveryMinutes: 45,
      sortOrder: 1,
      isActive: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'areas/area-hidden'), {
      areaId: 'area-hidden',
      nameEn: 'Disabled Area',
      nameHi: '',
      deliveryMinutes: 60,
      sortOrder: 99,
      isActive: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await setDoc(doc(db, 'banners/banner-live'), {
      bannerId: 'banner-live',
      title: 'Fresh Market Sale',
      targetType: 'none',
      sortOrder: 1,
      isActive: true,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'banners/banner-hidden'), {
      bannerId: 'banner-hidden',
      title: 'Inactive Banner',
      targetType: 'none',
      sortOrder: 2,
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
      approvalStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'products/prodA_changes'), {
      productId: 'prodA_changes',
      shopId: 'shopA',
      name: 'Desi Ghee',
      brand: 'Amul',
      categoryId: 'cat-grocery',
      price: 620,
      quantity: 1,
      unit: 'litre',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      approvalStatus: 'changes_requested',
      approvalNote: 'Upload clear photo',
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
      approvalStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'products/prodPending'), {
      productId: 'prodPending',
      shopId: 'shopB',
      name: 'Unapproved Rice',
      brand: 'Local',
      categoryId: 'cat-grocery',
      price: 70,
      quantity: 1,
      unit: 'kg',
      stockStatus: 'in_stock',
      imageUrl: '',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      approvalStatus: 'pending',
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
      approvalStatus: 'approved',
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
      approvalStatus: 'approved',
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

    await setDoc(doc(db, 'notifications/notif-shopA-secret'), {
      notificationId: 'notif-shopA-secret',
      recipientUid: 'seller-a-uid',
      recipientRole: 'seller',
      shopId: 'shopA',
      title: 'Private Order Alert',
      body: 'Customer ordered ₹500',
      type: 'order',
      relatedId: 'ord-seeded',
      isRead: false,
      createdAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'notifications/notif-all'), {
      notificationId: 'notif-all',
      recipientUid: null,
      recipientRole: 'all',
      shopId: null,
      title: 'Sunday Bazaar Open',
      body: 'Welcome to Naurangia Bazaar',
      type: 'promo',
      relatedId: null,
      isRead: false,
      createdAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'notifications/notif-cust-all'), {
      notificationId: 'notif-cust-all',
      recipientUid: null,
      recipientRole: 'customer',
      shopId: null,
      title: 'Customer Offer',
      body: 'Zero delivery fee',
      type: 'promo',
      relatedId: null,
      isRead: false,
      createdAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'notifications/notif-cust-shop-leak'), {
      notificationId: 'notif-cust-shop-leak',
      recipientUid: null,
      recipientRole: 'customer',
      shopId: 'shopA',
      title: 'Leaked Shop Alert',
      body: 'Should not leak in broadcast queries',
      type: 'order',
      relatedId: 'ord-seeded',
      isRead: false,
      createdAt: serverTimestamp(),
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
  if (testEnv) await testEnv.cleanup();
});

describe('Naurangia Bazaar Firestore Security Rules', () => {
  test('Public customers get read-only access to active approved catalog only', async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();

    await assertSucceeds(getDoc(doc(anonDb, 'shops/shopA')));
    await assertFails(getDoc(doc(anonDb, 'shops/shopHidden')));
    await assertFails(getDoc(doc(anonDb, 'shops/shopA/private/verification')));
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
    await assertFails(getDoc(doc(anonDb, 'products/prodPending')));
    await assertFails(getDoc(doc(anonDb, 'products/prodHidden')));
    await assertFails(getDoc(doc(anonDb, 'products/prodUnapprovedShop')));

    // Unfiltered products list without approvalStatus == 'approved' is blocked.
    await assertFails(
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

    // Exact query used by FirestoreProductRepository.watchPublicProducts().
    await assertSucceeds(
      getDocs(
        query(
          collection(anonDb, 'products'),
          where('isActive', '==', true),
          where('isModeratedBlocked', '==', false),
          where('shopPublic', '==', true),
          where('approvalStatus', '==', 'approved'),
          orderBy('updatedAt', 'desc'),
        ),
      ),
    );

    await assertSucceeds(getDoc(doc(anonDb, 'areas/naurangia')));
    await assertFails(getDoc(doc(anonDb, 'areas/area-hidden')));
    await assertSucceeds(getDoc(doc(anonDb, 'banners/banner-live')));
    await assertFails(getDoc(doc(anonDb, 'banners/banner-hidden')));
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

  test('Blocks self-admin registration, unverified admin emails, sub-admin escalation, seller escalation, and displaced sellers', async () => {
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
        verificationStatus: 'approved',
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

    // Sub-admin cannot modify super_admin, another admin, or promote anyone to super_admin (#7).
    const subAdmDb = subAdminContext().firestore();
    await assertFails(
      updateDoc(doc(subAdmDb, 'users/admin-uid'), {
        displayName: 'Hijacked',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(subAdmDb, 'users/subadmin-uid'), {
        isActive: false,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(subAdmDb, 'users/active-cust-uid'), {
        role: 'super_admin',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller cannot modify their own role, shopId, verificationStatus, or isActive.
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
    // Active seller CAN update own displayName/phone/area on /account (M6).
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'users/seller-a-uid'), {
        displayName: 'Ramesh Sharma Ji',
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
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), 'shops/shopA/private/verification'), {
        sellerUid: 'displaced-seller-uid',
      });
    });
    await assertFails(getDoc(doc(displacedDb, 'shops/shopA/private/verification')));
  });

  test('Admin can create shops, verified sellers, areas, categories, banners, settings, and moderate products', async () => {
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
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(admDb, 'shops/shopNew'), {
        isOpen: false,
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
        verificationStatus: 'approved',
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
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Admin updates area without touching createdAt (M4).
    await assertSucceeds(
      updateDoc(doc(admDb, 'areas/naurangia'), {
        deliveryMinutes: 35,
        isActive: true,
        updatedAt: serverTimestamp(),
      }),
    );

    // Admin creates and updates category with compressed imageUrl & bgColorHex; unsafe image fails.
    const catLogoDataUri = 'data:image/jpeg;base64,' + 'A'.repeat(120);
    await assertSucceeds(
      setDoc(doc(admDb, 'categories/cat-tools'), {
        categoryId: 'cat-tools',
        nameEn: 'Tools & Hardware',
        nameHi: 'टूल्स व हार्डवेयर',
        iconKey: 'hardware',
        imageUrl: catLogoDataUri,
        bgColorHex: '#EFEAFE',
        sortOrder: 5,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(admDb, 'categories/cat-tools'), {
        nameEn: 'Hardware Pro',
        imageUrl: '',
        bgColorHex: '',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(admDb, 'categories/cat-bad-img'), {
        categoryId: 'cat-bad-img',
        nameEn: 'Bad Img',
        nameHi: '',
        iconKey: 'category',
        imageUrl: 'data:image/svg+xml;base64,PHN2Zz4=',
        sortOrder: 6,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    await assertSucceeds(
      updateDoc(doc(admDb, 'products/prodA1'), {
        isActive: false,
        isModeratedBlocked: true,
        approvalStatus: 'rejected',
        approvalNote: 'Price error',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller cannot quick-edit or clear isModeratedBlocked on a rejected/blocked product (MAJOR-2).
    const sellerADb = sellerContext().firestore();
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const activeCustDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        isActive: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        price: 150,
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
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        price: 140,
        isModeratedBlocked: false,
        approvalStatus: 'pending',
        approvalNote: '',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller CAN edit and resubmit a rejected/blocked product to pending with empty approvalNote
    // while leaving isModeratedBlocked unchanged (MAJOR-2).
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        name: 'Mustard Oil (Corrected)',
        price: 140,
        isActive: true,
        approvalStatus: 'pending',
        approvalNote: '',
        updatedAt: serverTimestamp(),
      }),
    );

    // Resubmitted pending product with isModeratedBlocked: true remains hidden from customers
    // until admin re-approves.
    await assertFails(getDoc(doc(anonDb, 'products/prodA1')));
    await assertFails(getDoc(doc(activeCustDb, 'products/prodA1')));
    await assertFails(
      setDoc(doc(activeCustDb, 'users/active-cust-uid/basket/prodA1'), {
        productId: 'prodA1',
        shopId: 'shopA',
        quantityCount: 1,
        isChecked: false,
        note: '',
        productName: 'Mustard Oil (Corrected)',
        productNameHi: '',
        brand: 'Fortune',
        shopName: 'Sharma Kirana Store',
        shopNameHi: '',
        unitLabel: '1 Litre',
        savedPrice: 140,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Admin re-approves and clears isModeratedBlocked, making product visible again.
    await assertSucceeds(
      updateDoc(doc(admDb, 'products/prodA1'), {
        isActive: true,
        isModeratedBlocked: false,
        approvalStatus: 'approved',
        approvalNote: '',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(getDoc(doc(anonDb, 'products/prodA1')));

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
        deliveryEnabled: true,
        defaultDeliveryMinutes: 40,
        updatedAt: serverTimestamp(),
      }),
    );

    // Banner optional placement field validation: valid enum values succeed, invalid rejected.
    for (const placement of ['home_hero', 'home_promo', 'tutorials_top']) {
      await assertSucceeds(
        setDoc(doc(admDb, `banners/banner-${placement}`), {
          bannerId: `banner-${placement}`,
          title: `Banner ${placement}`,
          targetType: 'none',
          placement,
          sortOrder: 1,
          isActive: true,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      );
    }
    await assertFails(
      setDoc(doc(admDb, 'banners/banner-bad-placement'), {
        bannerId: 'banner-bad-placement',
        title: 'Bad Placement Banner',
        targetType: 'none',
        placement: 'invalid_slot',
        sortOrder: 1,
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Pending seller onboarding binds user, pending shop, private verification docs, and blocks cross-shop hijacking', async () => {
    const newSellerDb = sellerContext('pending-uid', 'pending@shop.in').firestore();
    const attackerDb = customerContext('hijacker-uid', 'hijack@gmail.com').firestore();
    const admDb = adminContext().firestore();

    // Attacker trying to register as pending seller pointing at victim shopA must FAIL (C1).
    await assertFails(
      setDoc(doc(attackerDb, 'users/hijacker-uid'), {
        uid: 'hijacker-uid',
        email: 'hijack@gmail.com',
        displayName: 'Hijacker',
        phone: '9876599999',
        role: 'seller',
        shopId: 'shopA',
        requestedShopId: 'shopA',
        isActive: true,
        verificationStatus: 'pending',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    // Omitting verificationStatus on user create must FAIL (C1).
    await assertFails(
      setDoc(doc(attackerDb, 'users/hijacker-uid'), {
        uid: 'hijacker-uid',
        email: 'hijack@gmail.com',
        displayName: 'No Status',
        phone: '9876599999',
        role: 'seller',
        shopId: 'shopFake',
        requestedShopId: 'shopFake',
        isActive: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Valid atomic pending seller onboarding batch SUCCEEDS (C1, C4).
    const validDocUri = 'data:image/jpeg;base64,' + 'D'.repeat(128);
    const batch = writeBatch(newSellerDb);
    batch.set(doc(newSellerDb, 'users/pending-uid'), {
      uid: 'pending-uid',
      email: 'pending@shop.in',
      displayName: 'New Owner',
      phone: '9876512345',
      role: 'seller',
      shopId: 'shopPending',
      requestedShopId: 'shopPending',
      isActive: true,
      verificationStatus: 'pending',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(newSellerDb, 'shops/shopPending'), {
      shopId: 'shopPending',
      name: 'Naurangia Medical',
      ownerName: 'New Owner',
      phone: '9876512345',
      whatsapp: '9876512345',
      address: 'Hospital Road',
      isOpen: true,
      isApproved: false,
      isActive: true,
      sellerUid: 'pending-uid',
      verificationStatus: 'pending',
      ratingAvg: 0,
      ratingCount: 0,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(newSellerDb, 'shops/shopPending/private/verification'), {
      shopId: 'shopPending',
      sellerUid: 'pending-uid',
      verificationDocs: [validDocUri],
      rejectionReason: '',
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(newSellerDb, 'notifications/notif-pending-1'), {
      notificationId: 'notif-pending-1',
      recipientUid: null,
      recipientRole: 'admin',
      shopId: 'shopPending',
      title: 'New Seller Registration',
      body: 'New Owner applied',
      type: 'approval',
      relatedId: 'shopPending',
      isRead: false,
      createdAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());

    // Repeating pending-shop notification after shopPending already exists MUST FAIL.
    await assertFails(
      setDoc(doc(newSellerDb, 'notifications/notif-pending-repeat'), {
        notificationId: 'notif-pending-repeat',
        recipientUid: null,
        recipientRole: 'admin',
        shopId: 'shopPending',
        title: 'Repeat Pending Notification',
        body: 'Spamming admin queue',
        type: 'approval',
        relatedId: 'shopPending',
        isRead: false,
        createdAt: serverTimestamp(),
      }),
    );

    // Private verification doc is readable ONLY by applicant owner and admin, NEVER outsider.
    await assertSucceeds(getDoc(doc(newSellerDb, 'shops/shopPending/private/verification')));
    await assertSucceeds(getDoc(doc(admDb, 'shops/shopPending/private/verification')));
    await assertFails(getDoc(doc(attackerDb, 'shops/shopPending/private/verification')));

    // Putting KYC verificationDocs directly on public shops doc is rejected.
    await assertFails(
      setDoc(doc(admDb, 'shops/shopWithKycLeak'), {
        shopId: 'shopWithKycLeak',
        name: 'Bad KYC Shop',
        ownerName: 'Owner',
        phone: '9876500011',
        whatsapp: '9876500011',
        address: 'Naurangia',
        isOpen: true,
        isApproved: true,
        isActive: true,
        verificationDocs: [validDocUri],
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Seller edits own permitted shop fields and products with approval moderation guarantees', async () => {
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

    // Permitted shop fields including shop imageUrl & posterUrl succeed (< 1000 expr).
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

    // Forbidden admin-only shop fields fail for seller.
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        isApproved: false,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        sellerUid: 'another-uid',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopA'), {
        name: 'Hijacked Shop Name',
        updatedAt: serverTimestamp(),
      }),
    );

    // Editing another shop fails.
    await assertFails(
      updateDoc(doc(sellerADb, 'shops/shopB'), {
        isOpen: false,
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller quick price/stock update on approved product preserves 'approved' (C2).
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        price: 152,
        stockStatus: 'low_stock',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller swapping catalog identity (name/imageUrl) while keeping 'approved' MUST FAIL (C2).
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodA1'), {
        name: 'Fake Counterfeit Brand',
        approvalStatus: 'approved',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller resubmitting a changes_requested product clears approvalNote and sets pending (M3).
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'products/prodA_changes'), {
        imageUrl: validLogoDataUri,
        approvalStatus: 'pending',
        approvalNote: '',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller creating product WITHOUT approvalStatus or with 'approved' fails (C2).
    await assertFails(
      setDoc(doc(sellerADb, 'products/prodSelfApprove'), {
        productId: 'prodSelfApprove',
        shopId: 'shopA',
        name: 'Bypass Oil',
        brand: 'Fake',
        categoryId: 'cat-grocery',
        price: 100,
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
      }),
    );

    // Seller creates valid pending product with compressed JPEG data URI for own shopA.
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
        imageUrls: [validLogoDataUri],
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus: 'pending',
        approvalNote: '',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Unsafe SVG/HTML data URI inside imageUrls fails validation (M8).
    await assertFails(
      setDoc(doc(sellerADb, 'products/prodUnsafeImgList'), {
        productId: 'prodUnsafeImgList',
        shopId: 'shopA',
        name: 'Bad Dal',
        brand: 'Tata',
        categoryId: 'cat-grocery',
        price: 100,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: '',
        imageUrls: ['data:image/svg+xml;base64,PHN2Zz4='],
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus: 'pending',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Cross-shop product creation/update and deletion fail.
    await assertFails(
      updateDoc(doc(sellerADb, 'products/prodB1'), {
        price: 999,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(sellerADb, 'products/prodB1')));

    // Batch product delete + auditLog succeeds, while spoofed delete log without actual deletion fails (Mo2).
    await assertFails(
      setDoc(doc(sellerADb, 'auditLogs/fakeDelLog'), {
        logId: 'fakeDelLog',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'product_delete',
        entityType: 'product',
        entityId: 'prodA2',
        shopId: 'shopA',
        summary: 'Fake delete without deleting product',
        timestamp: serverTimestamp(),
      }),
    );
    const delBatch = writeBatch(sellerADb);
    delBatch.delete(doc(sellerADb, 'products/prodA2'));
    delBatch.set(doc(sellerADb, 'auditLogs/delLogA2'), {
      logId: 'delLogA2',
      actorUid: 'seller-a-uid',
      actorRole: 'seller',
      action: 'product_delete',
      entityType: 'product',
      entityId: 'prodA2',
      shopId: 'shopA',
      summary: 'Deleted Toor Dal',
      timestamp: serverTimestamp(),
    });
    await assertSucceeds(delBatch.commit());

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

  test('Verified Seller saveProduct() flow succeeds WITH and WITHOUT settings/ui_controls existing', async () => {
    const sellerADb = sellerContext().firestore();
    const validLogoDataUri = 'data:image/jpeg;base64,' + 'A'.repeat(256);

    const buildSaveProductBatch = (productId, approvalStatus, extraProductFields = {}) => {
      const batch = writeBatch(sellerADb);
      batch.set(doc(sellerADb, `products/${productId}`), {
        productId,
        shopId: 'shopA',
        areaId: 'naurangia',
        name: 'Basmati Rice',
        nameHi: 'बासमती चावल',
        brand: 'India Gate',
        categoryId: 'cat-grocery',
        price: 110,
        mrp: 130,
        discountPercent: 15,
        quantity: 1,
        unit: 'kg',
        availableStockCount: 25,
        stockStatus: 'in_stock',
        imageUrl: validLogoDataUri,
        imageUrls: [validLogoDataUri],
        description: 'Aged long grain basmati rice',
        comparisonKey: 'india gate::basmati rice::1::kg',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus,
        approvalNote: '',
        isFeatured: false,
        orderCount: 0,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
        ...extraProductFields,
      });
      batch.set(doc(sellerADb, `auditLogs/log_${productId}`), {
        logId: `log_${productId}`,
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'product_create',
        entityType: 'product',
        entityId: productId,
        shopId: 'shopA',
        productId,
        summary: 'Added India Gate Basmati Rice (1 kg) at ₹110',
        previousValue: null,
        newValue: '₹110 | in_stock',
        timestamp: serverTimestamp(),
      });
      if (approvalStatus === 'pending') {
        batch.set(doc(sellerADb, `notifications/notif_${productId}`), {
          notificationId: `notif_${productId}`,
          recipientUid: null,
          recipientRole: 'admin',
          shopId: 'shopA',
          title: 'New Product Pending Approval',
          body: 'India Gate Basmati Rice (1 kg) awaits moderation.',
          type: 'approval',
          relatedId: productId,
          isRead: false,
          createdAt: serverTimestamp(),
        });
      }
      return batch;
    };

    // 1. WITHOUT settings/ui_controls existing:
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await deleteDoc(doc(ctx.firestore(), 'settings/ui_controls'));
    });
    const missingUiSnap = await assertSucceeds(getDoc(doc(sellerADb, 'settings/ui_controls')));
    expect(missingUiSnap.exists()).toBe(false);

    // Seller cannot self-approve when settings/ui_controls is absent.
    await assertFails(buildSaveProductBatch('prodNoUiApproved', 'approved').commit());

    // Seller creates pending product with full saveProduct() batch + media check/create.
    await assertSucceeds(buildSaveProductBatch('prodNoUiPending', 'pending').commit());
    const mediaCheckSnap = await assertSucceeds(
      getDoc(doc(sellerADb, 'media/prod_prodNoUiPending_0')),
    );
    expect(mediaCheckSnap.exists()).toBe(false);
    await assertSucceeds(
      setDoc(doc(sellerADb, 'media/prod_prodNoUiPending_0'), {
        mediaId: 'prod_prodNoUiPending_0',
        shopId: 'shopA',
        targetType: 'product_photo',
        targetId: 'prodNoUiPending',
        fullDataUri: 'data:image/jpeg;base64,' + 'A'.repeat(120),
        thumbDataUri: 'data:image/jpeg;base64,' + 'B'.repeat(40),
        fullBytes: 90,
        thumbBytes: 30,
        mimeType: 'image/jpeg',
        isDeleted: false,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // 2. WITH settings/ui_controls existing and autoApproveProducts == false:
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'settings/ui_controls'), {
        configVersion: 1,
        updatedByUid: 'admin-uid',
        global: {},
        customer: {},
        seller: { autoApproveProducts: false },
        overrides: {},
        updatedAt: serverTimestamp(),
      });
    });
    await assertFails(buildSaveProductBatch('prodUiFalseApproved', 'approved').commit());
    await assertSucceeds(buildSaveProductBatch('prodUiFalsePending', 'pending').commit());

    // 3. WITH settings/ui_controls existing and autoApproveProducts == true:
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'settings/ui_controls'), {
        configVersion: 2,
        updatedByUid: 'admin-uid',
        global: {},
        customer: {},
        seller: { autoApproveProducts: true },
        overrides: {},
        updatedAt: serverTimestamp(),
      });
    });
    await assertSucceeds(buildSaveProductBatch('prodUiTrueApproved', 'approved').commit());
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

  test('Orders and payments enforce atomic pairing, schema validation, transition integrity, and seller scoping', async () => {
    const custDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    const otherCustDb = customerContext('cust-2-uid', 'other@gmail.com').firestore();
    const sellerADb = sellerContext().firestore();
    const sellerBDb = sellerContext('seller-b-uid', 'sellerb@shop.in').firestore();

    // Tampered order (totalAmount: 0 or standalone order without payment) MUST FAIL (C3).
    const badOrder = buildOrderPayload({
      orderId: 'ord-bad',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 0,
    });
    const badBatch = writeBatch(custDb);
    badBatch.set(doc(custDb, 'orders/ord-bad'), badOrder);
    badBatch.set(
      doc(custDb, 'payments/ord-bad'),
      buildPaymentPayload({ orderId: 'ord-bad', customerUid: 'active-cust-uid', amount: 0 }),
    );
    await assertFails(badBatch.commit());

    // Forged standalone payment against victim shopA without matching order MUST FAIL (C3).
    await assertFails(
      setDoc(
        doc(custDb, 'payments/ord-fake'),
        buildPaymentPayload({ orderId: 'ord-fake', customerUid: 'active-cust-uid', amount: 500 }),
      ),
    );

    // Tampered unitPrice below catalog product price (₹10 vs ₹145) MUST FAIL (#2).
    const underpricedOrder = buildOrderPayload({
      orderId: 'ord-cheap',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 20,
    });
    underpricedOrder.items[0].unitPrice = 10;
    underpricedOrder.items[0].lineTotal = 20;
    const cheapBatch = writeBatch(custDb);
    cheapBatch.set(doc(custDb, 'orders/ord-cheap'), underpricedOrder);
    cheapBatch.set(
      doc(custDb, 'payments/ord-cheap'),
      buildPaymentPayload({ orderId: 'ord-cheap', customerUid: 'active-cust-uid', amount: 20 }),
    );
    await assertFails(cheapBatch.commit());

    // Malformed items[1] MUST FAIL (#2).
    const extraBadOrder = buildOrderPayload({
      orderId: 'ord-bad-extra',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 340,
    });
    extraBadOrder.items.push({ productId: 'bad', extraField: 'evil', quantity: -1 });
    const extraBadBatch = writeBatch(custDb);
    extraBadBatch.set(doc(custDb, 'orders/ord-bad-extra'), extraBadOrder);
    extraBadBatch.set(
      doc(custDb, 'payments/ord-bad-extra'),
      buildPaymentPayload({ orderId: 'ord-bad-extra', customerUid: 'active-cust-uid', amount: 340 }),
    );
    await assertFails(extraBadBatch.commit());

    // Seed a 2nd approved product in shopA to test multi-item order verification.
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'products/prodA_sugar'), {
        productId: 'prodA_sugar',
        shopId: 'shopA',
        name: 'Desi Sugar',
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

    const sugarItem = {
      productId: 'prodA_sugar',
      productName: 'Desi Sugar',
      productNameHi: 'चीनी',
      brand: 'Dhampur',
      unitLabel: '1 kg',
      quantity: 1,
      unitPrice: 45,
      mrp: 50,
      lineTotal: 45,
      imageUrl: '',
    };

    // Valid 2-item atomic checkout (prodA1 ₹290 + prodA_sugar ₹45 = ₹335) SUCCEEDS.
    const multiOkOrder = buildOrderPayload({
      orderId: 'ord-multi-ok',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 335,
    });
    multiOkOrder.items.push(sugarItem);
    const multiOkBatch = writeBatch(custDb);
    multiOkBatch.set(doc(custDb, 'orders/ord-multi-ok'), multiOkOrder);
    multiOkBatch.set(
      doc(custDb, 'payments/ord-multi-ok'),
      buildPaymentPayload({ orderId: 'ord-multi-ok', customerUid: 'active-cust-uid', amount: 335 }),
    );
    await assertSucceeds(multiOkBatch.commit());

    // Shopping List 3-item order (<= 50 items) now succeeds when subtotal covers validated items.
    const threeItemOrder = buildOrderPayload({
      orderId: 'ord-three-ok',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 380,
    });
    for (let k = 0; k < 2; k++) threeItemOrder.items.push({ ...sugarItem });
    const threeBatch = writeBatch(custDb);
    threeBatch.set(doc(custDb, 'orders/ord-three-ok'), threeItemOrder);
    threeBatch.set(
      doc(custDb, 'payments/ord-three-ok'),
      buildPaymentPayload({ orderId: 'ord-three-ok', customerUid: 'active-cust-uid', amount: 380 }),
    );
    await assertSucceeds(threeBatch.commit());

    // Over-cap 51-item order MUST FAIL.
    const fiftyOneOrder = buildOrderPayload({
      orderId: 'ord-51-bad',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 2540,
    });
    for (let k = 0; k < 50; k++) fiftyOneOrder.items.push({ ...sugarItem });
    const fiftyOneBatch = writeBatch(custDb);
    fiftyOneBatch.set(doc(custDb, 'orders/ord-51-bad'), fiftyOneOrder);
    fiftyOneBatch.set(
      doc(custDb, 'payments/ord-51-bad'),
      buildPaymentPayload({ orderId: 'ord-51-bad', customerUid: 'active-cust-uid', amount: 2540 }),
    );
    await assertFails(fiftyOneBatch.commit());

    // Shopping List pending order with deliveryFee=15, landmark & deliverySlot MUST SUCCEED.
    const pendingShoppingOrder = buildOrderPayload({
      orderId: 'ord-sl-pending-ok',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 335,
    });
    pendingShoppingOrder.status = 'pending';
    pendingShoppingOrder.deliveryFee = 15;
    pendingShoppingOrder.totalAmount = 350;
    pendingShoppingOrder.landmark = 'Kali Mandir ke paas';
    pendingShoppingOrder.deliverySlot = 'Morning 11 AM–1 PM';
    pendingShoppingOrder.deliveryNote = 'Slot: Morning 11 AM–1 PM';
    pendingShoppingOrder.items.push({ ...sugarItem });
    pendingShoppingOrder.statusHistory = [{
      status: 'pending',
      note: 'Order placed via Shopping List (Morning 11 AM–1 PM)',
      updatedByUid: 'active-cust-uid',
      at: new Date().toISOString(),
    }];
    const pendingSlBatch = writeBatch(custDb);
    pendingSlBatch.set(doc(custDb, 'orders/ord-sl-pending-ok'), pendingShoppingOrder);
    pendingSlBatch.set(
      doc(custDb, 'payments/ord-sl-pending-ok'),
      buildPaymentPayload({ orderId: 'ord-sl-pending-ok', customerUid: 'active-cust-uid', amount: 350 }),
    );
    await assertSucceeds(pendingSlBatch.commit());

    // Mixed-shop items inside a single order document MUST FAIL (client splits by shopId).
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'products/prodB_phone'), {
        productId: 'prodB_phone',
        shopId: 'shopB',
        name: 'Budget Phone',
        brand: 'Xiaomi',
        categoryId: 'cat-electronics',
        price: 14990,
        quantity: 1,
        unit: 'pcs',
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
    const mixedShopOrder = buildOrderPayload({
      orderId: 'ord-mixed-shop-bad',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 15280,
    });
    mixedShopOrder.status = 'pending';
    mixedShopOrder.deliveryFee = 15;
    mixedShopOrder.totalAmount = 15295;
    mixedShopOrder.landmark = 'Main Road';
    mixedShopOrder.deliverySlot = 'Morning 11 AM–1 PM';
    mixedShopOrder.statusHistory = [{
      status: 'pending',
      note: 'Order placed via Shopping List',
      updatedByUid: 'active-cust-uid',
      at: new Date().toISOString(),
    }];
    mixedShopOrder.items.push({
      productId: 'prodB_phone',
      productName: 'Budget Phone',
      productNameHi: '',
      brand: 'Xiaomi',
      unitLabel: '1 pcs',
      quantity: 1,
      unitPrice: 14990,
      mrp: 19999,
      lineTotal: 14990,
      imageUrl: '',
    });
    const mixedBatch = writeBatch(custDb);
    mixedBatch.set(doc(custDb, 'orders/ord-mixed-shop-bad'), mixedShopOrder);
    mixedBatch.set(
      doc(custDb, 'payments/ord-mixed-shop-bad'),
      buildPaymentPayload({ orderId: 'ord-mixed-shop-bad', customerUid: 'active-cust-uid', amount: 15295 }),
    );
    await assertFails(mixedBatch.commit());

    // Subtotal mismatch on 2-item order (paying only ₹290 for ₹335 basket) MUST FAIL.
    const subtotalTamperOrder = buildOrderPayload({
      orderId: 'ord-sub-tamper',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 290,
    });
    subtotalTamperOrder.items.push({ ...sugarItem });
    const subTamperBatch = writeBatch(custDb);
    subTamperBatch.set(doc(custDb, 'orders/ord-sub-tamper'), subtotalTamperOrder);
    subTamperBatch.set(
      doc(custDb, 'payments/ord-sub-tamper'),
      buildPaymentPayload({ orderId: 'ord-sub-tamper', customerUid: 'active-cust-uid', amount: 290 }),
    );
    await assertFails(subTamperBatch.commit());

    // Non-string items[1].productName (TypeError DoS attempt) MUST FAIL.
    const typeBadOrder = buildOrderPayload({
      orderId: 'ord-type-bad',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 335,
    });
    typeBadOrder.items.push({ ...sugarItem, productName: { evil: true } });
    const typeBadBatch = writeBatch(custDb);
    typeBadBatch.set(doc(custDb, 'orders/ord-type-bad'), typeBadOrder);
    typeBadBatch.set(
      doc(custDb, 'payments/ord-type-bad'),
      buildPaymentPayload({ orderId: 'ord-type-bad', customerUid: 'active-cust-uid', amount: 335 }),
    );
    await assertFails(typeBadBatch.commit());

    // SVG XSS data URI in items[1].imageUrl MUST FAIL.
    const svgBadOrder = buildOrderPayload({
      orderId: 'ord-svg-bad',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 335,
    });
    svgBadOrder.items.push({ ...sugarItem, imageUrl: 'data:image/svg+xml;base64,PHN2Zz4=' });
    const svgBadBatch = writeBatch(custDb);
    svgBadBatch.set(doc(custDb, 'orders/ord-svg-bad'), svgBadOrder);
    svgBadBatch.set(
      doc(custDb, 'payments/ord-svg-bad'),
      buildPaymentPayload({ orderId: 'ord-svg-bad', customerUid: 'active-cust-uid', amount: 335 }),
    );
    await assertFails(svgBadBatch.commit());

    // Underpriced items[1] against catalog price MUST FAIL.
    const priceTamperSecond = buildOrderPayload({
      orderId: 'ord-price2-bad',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      amount: 291,
    });
    priceTamperSecond.items.push({ ...sugarItem, unitPrice: 1, lineTotal: 1 });
    const priceTamperBatch = writeBatch(custDb);
    priceTamperBatch.set(doc(custDb, 'orders/ord-price2-bad'), priceTamperSecond);
    priceTamperBatch.set(
      doc(custDb, 'payments/ord-price2-bad'),
      buildPaymentPayload({ orderId: 'ord-price2-bad', customerUid: 'active-cust-uid', amount: 291 }),
    );
    await assertFails(priceTamperBatch.commit());

    // Valid atomic checkout batch (UPI with UTR ref) SUCCEEDS.
    const validBatch = writeBatch(custDb);
    validBatch.set(
      doc(custDb, 'orders/ord-1'),
      buildOrderPayload({
        orderId: 'ord-1',
        customerUid: 'active-cust-uid',
        customerName: 'Ravi Kumar',
        paymentMethod: 'upi',
        paymentStatus: 'submitted',
        upiTransactionRef: 'UTR123456',
      }),
    );
    validBatch.set(
      doc(custDb, 'payments/ord-1'),
      buildPaymentPayload({
        orderId: 'ord-1',
        customerUid: 'active-cust-uid',
        method: 'upi',
        status: 'submitted',
        upiTransactionRef: 'UTR123456',
      }),
    );
    validBatch.set(doc(custDb, 'notifications/notif-ord-1'), {
      notificationId: 'notif-ord-1',
      recipientUid: 'seller-a-uid',
      recipientRole: 'seller',
      shopId: 'shopA',
      title: 'New Order Received (2 items)',
      body: 'Ravi Kumar ordered ₹290 for Naurangia.',
      type: 'order',
      relatedId: 'ord-1',
      isRead: false,
      createdAt: serverTimestamp(),
    });
    await assertSucceeds(validBatch.commit());

    // Repeat notification targeting already-created ord-1 MUST FAIL (#8).
    await assertFails(
      setDoc(doc(custDb, 'notifications/notif-ord-repeat'), {
        notificationId: 'notif-ord-repeat',
        recipientUid: 'seller-a-uid',
        recipientRole: 'seller',
        shopId: 'shopA',
        title: 'Repeat',
        body: 'Spamming old order',
        type: 'order',
        relatedId: 'ord-1',
        isRead: false,
        createdAt: serverTimestamp(),
      }),
    );

    // Scoping: customer owner and shopA seller can read; other customer and shopB seller cannot.
    await assertSucceeds(getDoc(doc(custDb, 'orders/ord-1')));
    await assertSucceeds(getDoc(doc(sellerADb, 'orders/ord-1')));
    await assertFails(getDoc(doc(otherCustDb, 'orders/ord-1')));
    await assertFails(getDoc(doc(sellerBDb, 'orders/ord-1')));

    // Seller A verifies UPI payment atomically across orders + payments.
    const payBatch = writeBatch(sellerADb);
    payBatch.update(doc(sellerADb, 'orders/ord-1'), {
      paymentStatus: 'paid',
      updatedAt: serverTimestamp(),
    });
    payBatch.update(doc(sellerADb, 'payments/ord-1'), {
      status: 'paid',
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(payBatch.commit());

    // No-op payment update keeping 'paid' when delivering pre-paid order SUCCEEDS (#3).
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'payments/ord-1'), {
        status: 'paid',
        updatedAt: serverTimestamp(),
      }),
    );

    // Cannot revert 'paid' payment back to 'failed' (C3).
    const revertPayBatch = writeBatch(sellerADb);
    revertPayBatch.update(doc(sellerADb, 'orders/ord-1'), {
      paymentStatus: 'failed',
      updatedAt: serverTimestamp(),
    });
    revertPayBatch.update(doc(sellerADb, 'payments/ord-1'), {
      status: 'failed',
      updatedAt: serverTimestamp(),
    });
    await assertFails(revertPayBatch.commit());

    // Seller A advances order status placed -> delivered cleanly, then cannot reopen delivered -> confirmed.
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'orders/ord-1'), {
        status: 'delivered',
        statusHistory: [
          {
            status: 'placed',
            note: 'Order placed by customer',
            updatedByUid: 'active-cust-uid',
            at: '2026-12-24T12:00:00.000Z',
          },
          {
            status: 'delivered',
            note: 'Delivered by hand',
            updatedByUid: 'seller-a-uid',
            at: '2026-12-24T12:30:00.000Z',
          },
        ],
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerADb, 'orders/ord-1'), {
        status: 'confirmed',
        statusHistory: [
          {
            status: 'placed',
            note: 'Order placed by customer',
            updatedByUid: 'active-cust-uid',
            at: '2026-12-24T12:00:00.000Z',
          },
          {
            status: 'delivered',
            note: 'Delivered by hand',
            updatedByUid: 'seller-a-uid',
            at: '2026-12-24T12:30:00.000Z',
          },
          {
            status: 'confirmed',
            note: 'Reopen tamper',
            updatedByUid: 'seller-a-uid',
            at: '2026-12-24T12:40:00.000Z',
          },
        ],
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Notifications, reviews, support tickets, and customer basket adhere strictly to scoped security rules', async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const custDb = customerContext('cust-uid', 'customer@gmail.com').firestore();
    const activeCustDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    const sellerADb = sellerContext().firestore();
    const sellerBDb = sellerContext('seller-b-uid', 'sellerb@shop.in').firestore();
    const otherCustDb = customerContext('cust-2-uid', 'other@gmail.com').firestore();

    // Broadcast queries without shopId == null fail; scoped notification list queries SUCCEED (M2, #4).
    await assertFails(
      getDocs(
        query(
          collection(activeCustDb, 'notifications'),
          where('recipientUid', '==', null),
          where('recipientRole', '==', 'customer'),
          orderBy('createdAt', 'desc'),
          limit(15),
        ),
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(activeCustDb, 'notifications'),
          where('recipientUid', '==', 'active-cust-uid'),
          orderBy('createdAt', 'desc'),
          limit(40),
        ),
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(activeCustDb, 'notifications'),
          where('recipientUid', '==', null),
          where('recipientRole', '==', 'all'),
          where('shopId', '==', null),
          orderBy('createdAt', 'desc'),
          limit(15),
        ),
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(activeCustDb, 'notifications'),
          where('recipientUid', '==', null),
          where('recipientRole', '==', 'customer'),
          where('shopId', '==', null),
          orderBy('createdAt', 'desc'),
          limit(15),
        ),
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(sellerADb, 'notifications'),
          where('shopId', '==', 'shopA'),
          where('recipientRole', '==', 'seller'),
          orderBy('createdAt', 'desc'),
          limit(30),
        ),
      ),
    );
    await assertFails(getDoc(doc(sellerBDb, 'notifications/notif-shopA-secret')));
    await assertFails(getDoc(doc(activeCustDb, 'notifications/notif-shopA-secret')));

    // Broadcast markAsRead blocked for customers (M5); own shop order markAsRead works for sellerA.
    await assertFails(
      updateDoc(doc(activeCustDb, 'notifications/notif-all'), { isRead: true }),
    );
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'notifications/notif-shopA-secret'), { isRead: true }),
    );
    // Notification spam & null-sellerUid cross-seller leak blocked (C5, #4).
    await assertFails(
      setDoc(doc(activeCustDb, 'notifications/spam1'), {
        notificationId: 'spam1',
        recipientUid: null,
        recipientRole: 'admin',
        shopId: 'shopA',
        title: 'Spam',
        body: 'Fake admin notification',
        type: 'approval',
        relatedId: 'shopA',
        isRead: false,
        createdAt: serverTimestamp(),
      }),
    );

    // Non-existent review get denies cleanly (#6); active customer submits valid review & sellerA replies (Mo1).
    await assertFails(getDoc(doc(anonDb, 'reviews/does-not-exist')));
    await assertFails(
      setDoc(doc(activeCustDb, 'reviews/rev-spoof'), {
        reviewId: 'rev-spoof',
        shopId: 'shopA',
        shopName: 'Sharma Kirana Store',
        productId: null,
        productName: '',
        orderId: null,
        customerUid: 'active-cust-uid',
        customerName: 'Fake Name',
        rating: 5,
        comment: 'Great!',
        sellerReply: '',
        isVisible: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      setDoc(doc(activeCustDb, 'reviews/rev-1'), {
        reviewId: 'rev-1',
        shopId: 'shopA',
        shopName: 'Sharma Kirana Store',
        productId: 'prodA1',
        productName: 'Mustard Oil',
        orderId: null,
        customerUid: 'active-cust-uid',
        customerName: 'Ravi Kumar',
        rating: 5,
        comment: 'Fresh oil and fast delivery!',
        sellerReply: '',
        isVisible: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(sellerADb, 'reviews/rev-1'), {
        sellerReply: 'Thank you Ravi ji!',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(sellerBDb, 'reviews/rev-1'), {
        sellerReply: 'Competitor hijacking reply',
        updatedAt: serverTimestamp(),
      }),
    );

    // Support tickets validate schema, ownership, and append-only requester messages (M7).
    await assertSucceeds(
      setDoc(doc(activeCustDb, 'supportTickets/tkt-1'), {
        ticketId: 'tkt-1',
        requesterUid: 'active-cust-uid',
        requesterRole: 'customer',
        requesterName: 'Ravi Kumar',
        requesterPhone: '9876543216',
        shopId: null,
        subject: 'Delivery question',
        message: 'When do orders close?',
        category: 'general',
        status: 'open',
        adminReply: '',
        messages: [
          {
            senderUid: 'active-cust-uid',
            senderRole: 'customer',
            senderName: 'Ravi Kumar',
            text: 'When do orders close?',
            sentAt: '2026-12-24T12:00:00.000Z',
          },
        ],
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    // Forging admin role in reply fails.
    await assertFails(
      updateDoc(doc(activeCustDb, 'supportTickets/tkt-1'), {
        messages: [
          {
            senderUid: 'active-cust-uid',
            senderRole: 'customer',
            senderName: 'Ravi Kumar',
            text: 'When do orders close?',
            sentAt: '2026-12-24T12:00:00.000Z',
          },
          {
            senderUid: 'active-cust-uid',
            senderRole: 'admin',
            senderName: 'Fake Admin',
            text: 'Refund approved',
            sentAt: '2026-12-24T12:05:00.000Z',
          },
        ],
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(activeCustDb, 'supportTickets/tkt-1'), {
        messages: [
          {
            senderUid: 'active-cust-uid',
            senderRole: 'customer',
            senderName: 'Ravi Kumar',
            text: 'When do orders close?',
            sentAt: '2026-12-24T12:00:00.000Z',
          },
          {
            senderUid: 'active-cust-uid',
            senderRole: 'customer',
            senderName: 'Ravi Kumar',
            text: 'Please respond soon.',
            sentAt: '2026-12-24T12:05:00.000Z',
          },
        ],
        updatedAt: serverTimestamp(),
      }),
    );

    // Self-registration as customer requires explicit verificationStatus: 'approved'.
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid'), {
        uid: 'cust-uid',
        email: 'wrong@gmail.com',
        displayName: 'Forged Email',
        phone: '9876543210',
        role: 'customer',
        shopId: null,
        isActive: true,
        verificationStatus: 'approved',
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
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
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

    // Customer manages own basket for approved active products only.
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
    await assertFails(
      setDoc(doc(custDb, 'users/cust-uid/basket/prodPending'), {
        productId: 'prodPending',
        shopId: 'shopB',
        quantityCount: 1,
        isChecked: false,
        note: '',
        productName: 'Unapproved Rice',
        productNameHi: '',
        brand: 'Local',
        shopName: 'Verma General Store',
        shopNameHi: '',
        unitLabel: '1 kg',
        savedPrice: 70,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(getDoc(doc(otherCustDb, 'users/cust-uid/basket/prodA1')));
    await assertFails(getDoc(doc(anonDb, 'users/cust-uid/basket/prodA1')));
    await assertSucceeds(deleteDoc(doc(custDb, 'users/cust-uid/basket/prodA1')));
  });

  it('enforces public read / admin-only write on daily_spotlight and bazaar_feed', async () => {
    const adminDb = adminContext().firestore();
    const custDb = customerContext().firestore();
    const sellerDb = sellerContext().firestore();
    const anonDb = testEnv.unauthenticatedContext().firestore();

    const validSpotlight = {
      shopOfTheDay: {
        shopId: 'shopA',
        shopName: 'Sharma Kirana Store',
        area: 'Naurangia',
        tagline: 'Trusted daily essentials',
        taglineHi: 'प्रतिदिन की विश्वसनीय दुकान',
        imageUrl: '',
        isActive: true,
        updatedAt: serverTimestamp(),
      },
      productOfTheDay: {
        productId: 'prodA1',
        shopId: 'shopA',
        shopName: 'Sharma Kirana Store',
        productName: 'Fortune Mustard Oil',
        price: 145,
        mrp: 165,
        imageUrl: '',
        area: 'Naurangia',
        isActive: true,
        updatedAt: serverTimestamp(),
      },
      updatedAt: serverTimestamp(),
    };

    // Only admin can write settings/daily_spotlight
    await assertFails(
      setDoc(doc(custDb, 'settings/daily_spotlight'), validSpotlight),
    );
    await assertFails(
      setDoc(doc(sellerDb, 'settings/daily_spotlight'), validSpotlight),
    );
    await assertFails(
      setDoc(doc(anonDb, 'settings/daily_spotlight'), validSpotlight),
    );
    await assertSucceeds(
      setDoc(doc(adminDb, 'settings/daily_spotlight'), validSpotlight),
    );

    // Public/customer/seller can read settings/daily_spotlight
    await assertSucceeds(getDoc(doc(anonDb, 'settings/daily_spotlight')));
    await assertSucceeds(getDoc(doc(custDb, 'settings/daily_spotlight')));
    await assertSucceeds(getDoc(doc(sellerDb, 'settings/daily_spotlight')));

    // bazaar_feed: published item readable by all; unpublished readable only by admin
    const publishedStory = {
      type: 'seller_story',
      title: 'Sharma Ji 25 Year Journey',
      titleHi: 'शर्मा जी की 25 साल की यात्रा',
      summary: 'Serving Naurangia families since 2001.',
      content: 'Full story text.',
      imageUrl: '',
      youtubeUrl: '',
      linkedShopId: 'shopA',
      area: 'Naurangia',
      isPublished: true,
      priority: 5,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
    const draftUpdate = {
      type: 'local_update',
      title: 'Unpublished Draft Market Update',
      titleHi: '',
      summary: 'Draft only',
      content: 'Hidden until approved',
      imageUrl: '',
      youtubeUrl: '',
      linkedShopId: '',
      area: 'all',
      isPublished: false,
      priority: 1,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };

    await assertFails(
      setDoc(doc(custDb, 'bazaar_feed/story-1'), publishedStory),
    );
    await assertFails(
      setDoc(doc(sellerDb, 'bazaar_feed/story-1'), publishedStory),
    );
    await assertSucceeds(
      setDoc(doc(adminDb, 'bazaar_feed/story-1'), publishedStory),
    );
    await assertSucceeds(
      setDoc(doc(adminDb, 'bazaar_feed/draft-1'), draftUpdate),
    );

    // Invalid feed type should be rejected even for admin
    await assertFails(
      setDoc(doc(adminDb, 'bazaar_feed/bad-type'), {
        ...publishedStory,
        type: 'unknown_type',
      }),
    );

    // Customer & anon can read published feed item and query published items
    await assertSucceeds(getDoc(doc(anonDb, 'bazaar_feed/story-1')));
    await assertSucceeds(getDoc(doc(custDb, 'bazaar_feed/story-1')));
    await assertSucceeds(
      getDocs(
        query(
          collection(anonDb, 'bazaar_feed'),
          where('type', '==', 'seller_story'),
          where('isPublished', '==', true),
        ),
      ),
    );

    // Customer & anon cannot read or query unpublished feed items; admin can
    await assertFails(getDoc(doc(anonDb, 'bazaar_feed/draft-1')));
    await assertFails(getDoc(doc(custDb, 'bazaar_feed/draft-1')));
    await assertFails(getDocs(collection(custDb, 'bazaar_feed')));
    await assertSucceeds(getDoc(doc(adminDb, 'bazaar_feed/draft-1')));
    await assertSucceeds(getDocs(collection(adminDb, 'bazaar_feed')));

    // Non-bootstrap logged-in admin (users/{uid}.role == 'admin') can also manage daily_spotlight & bazaar_feed
    const subAdmDb = subAdminContext().firestore();
    await assertSucceeds(
      setDoc(doc(subAdmDb, 'settings/daily_spotlight'), validSpotlight),
    );
    await assertSucceeds(
      setDoc(doc(subAdmDb, 'bazaar_feed/guide-1'), {
        feedId: 'guide-1',
        type: 'how_to_use',
        title: 'How to Compare Prices',
        titleHi: 'भाव तुलना कैसे करें',
        summary: 'Short Summary',
        content: '',
        imageUrl: '',
        youtubeUrl: 'https://youtu.be/dQw4w9WgXcQ',
        linkedShopId: null,
        area: 'all',
        isPublished: true,
        priority: 10,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(subAdmDb, 'bazaar_feed/guide-1'), {
        priority: 12,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(doc(subAdmDb, 'bazaar_feed/guide-1')));

    // Only admin can delete feed items
    await assertFails(deleteDoc(doc(custDb, 'bazaar_feed/story-1')));
    await assertSucceeds(deleteDoc(doc(adminDb, 'bazaar_feed/draft-1')));
  });

  test('Google Play In-App Account Deletion: active customer and seller can delete their own users/{uid} document and basket items', async () => {
    const activeCustDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    const sellerADb = sellerContext('seller-a-uid', 'sellera@shop.in').firestore();

    await assertSucceeds(
      setDoc(doc(activeCustDb, 'users/active-cust-uid/basket/prodA1'), {
        productId: 'prodA1',
        shopId: 'shopA',
        quantityCount: 1,
        isChecked: false,
        note: '',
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

    // Active customer deletes own basket item and own users/{uid} document.
    await assertSucceeds(deleteDoc(doc(activeCustDb, 'users/active-cust-uid/basket/prodA1')));
    await assertSucceeds(deleteDoc(doc(activeCustDb, 'users/active-cust-uid')));

    // Active seller deletes own users/{uid} document.
    await assertSucceeds(deleteDoc(doc(sellerADb, 'users/seller-a-uid')));
  });

  test('Google Play In-App Account Deletion: orphaned customer basket and inactive seller cleanup succeed for owner', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await deleteDoc(doc(db, 'users/active-cust-uid'));
      await setDoc(doc(db, 'users/active-cust-uid/basket/prodB1'), {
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
      });
      await setDoc(doc(db, 'users/seller-suspended-uid/basket/prodA1'), {
        productId: 'prodA1',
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
        savedPrice: 145,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
    });

    const activeCustDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    const suspendedSellerDb = sellerContext('seller-suspended-uid', 'suspended@shop.in').firestore();

    await assertSucceeds(getDocs(collection(activeCustDb, 'users/active-cust-uid/basket')));
    await assertSucceeds(deleteDoc(doc(activeCustDb, 'users/active-cust-uid/basket/prodB1')));
    await assertSucceeds(getDocs(collection(suspendedSellerDb, 'users/seller-suspended-uid/basket')));
    await assertSucceeds(deleteDoc(doc(suspendedSellerDb, 'users/seller-suspended-uid/basket/prodA1')));
    await assertSucceeds(deleteDoc(doc(suspendedSellerDb, 'users/seller-suspended-uid')));
  });

  test('Google Play In-App Account Deletion: customer cannot delete another user document or basket', async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const otherCustDb = customerContext('cust-2-uid', 'other@gmail.com').firestore();
    const activeCustDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();

    await assertSucceeds(
      setDoc(doc(activeCustDb, 'users/active-cust-uid/basket/prodA1'), {
        productId: 'prodA1',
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
        savedPrice: 145,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    await assertFails(deleteDoc(doc(anonDb, 'users/active-cust-uid')));
    await assertFails(deleteDoc(doc(otherCustDb, 'users/active-cust-uid')));
    await assertFails(deleteDoc(doc(otherCustDb, 'users/seller-a-uid')));
    await assertFails(deleteDoc(doc(otherCustDb, 'users/active-cust-uid/basket/prodA1')));
    // Deleting a non-existent own user doc is also denied (resource != null).
    await assertFails(deleteDoc(doc(otherCustDb, 'users/cust-2-uid')));
  });

  test('Google Play In-App Account Deletion: admin, super_admin, and staff with adminStatus cannot self-delete via client rule', async () => {
    const adminDb = adminContext().firestore();
    const subAdmDb = subAdminContext().firestore();
    const subStaffDb = testEnv
      .authenticatedContext('sub-staff-uid', {
        email: 'substaff@naurangiabazaar.in',
        email_verified: true,
      })
      .firestore();
    const adminStatusCustDb = testEnv
      .authenticatedContext('admin-status-cust-uid', {
        email: 'staffcust@naurangiabazaar.in',
        email_verified: true,
      })
      .firestore();
    const superEmailCustDb = testEnv
      .authenticatedContext('super-email-cust-uid', {
        email: ADMIN_EMAIL,
        email_verified: true,
      })
      .firestore();

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'users/sub-staff-uid'), {
        uid: 'sub-staff-uid',
        email: 'substaff@naurangiabazaar.in',
        displayName: 'Sub Admin Staff',
        phone: '9876500010',
        role: 'sub_admin',
        shopId: null,
        isActive: true,
        adminStatus: 'active',
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'users/admin-status-cust-uid'), {
        uid: 'admin-status-cust-uid',
        email: 'staffcust@naurangiabazaar.in',
        displayName: 'Staff With AdminStatus',
        phone: '9876500011',
        role: 'customer',
        shopId: null,
        isActive: true,
        adminStatus: 'active',
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'users/super-email-cust-uid'), {
        uid: 'super-email-cust-uid',
        email: ADMIN_EMAIL,
        displayName: 'Bootstrap Email Guard',
        phone: '9876500012',
        role: 'customer',
        shopId: null,
        isActive: true,
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
    });

    // Super admin and role == 'admin' cannot delete their own user doc or another user's doc.
    await assertFails(deleteDoc(doc(adminDb, 'users/admin-uid')));
    await assertFails(deleteDoc(doc(adminDb, 'users/active-cust-uid')));
    await assertFails(deleteDoc(doc(subAdmDb, 'users/subadmin-uid')));

    // Sub-admin with adminStatus and any doc carrying adminStatus or bootstrap super-admin email are blocked.
    await assertFails(deleteDoc(doc(subStaffDb, 'users/sub-staff-uid')));
    await assertFails(deleteDoc(doc(adminStatusCustDb, 'users/admin-status-cust-uid')));
    await assertFails(deleteDoc(doc(superEmailCustDb, 'users/super-email-cust-uid')));
  });

  test('Google Sign-In without top-level token.email can create and manage own synthetic-email customer profile only', async () => {
    const googleNoEmailDb = testEnv
      .authenticatedContext('google-no-email-uid', {
        firebase: { sign_in_provider: 'google.com' },
      })
      .firestore();
    const emptyClaimsDb = testEnv
      .authenticatedContext('empty-claims-uid', {})
      .firestore();
    const emailCustomerDb = customerContext('has-email-uid', 'real@gmail.com').firestore();

    const baseCustomerPayload = (uid, email) => ({
      uid,
      email,
      displayName: 'Google Customer',
      phone: '',
      role: 'customer',
      shopId: null,
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    // Cannot spoof another user's email, bootstrap admin email, phone-synthetic email, or another UID.
    await assertFails(
      setDoc(
        doc(googleNoEmailDb, 'users/google-no-email-uid'),
        baseCustomerPayload('google-no-email-uid', 'victim@gmail.com'),
      ),
    );
    await assertFails(
      setDoc(
        doc(googleNoEmailDb, 'users/google-no-email-uid'),
        baseCustomerPayload('google-no-email-uid', ADMIN_EMAIL),
      ),
    );
    await assertFails(
      setDoc(
        doc(googleNoEmailDb, 'users/google-no-email-uid'),
        baseCustomerPayload('google-no-email-uid', 'm9876543210@user.naurangiabazaar.in'),
      ),
    );
    await assertFails(
      setDoc(
        doc(googleNoEmailDb, 'users/google-no-email-uid'),
        baseCustomerPayload('google-no-email-uid', 'other-uid@user.naurangiabazaar.in'),
      ),
    );
    await assertFails(
      setDoc(
        doc(googleNoEmailDb, 'users/other-uid'),
        baseCustomerPayload('other-uid', 'other-uid@user.naurangiabazaar.in'),
      ),
    );

    // Cannot self-escalate role or attach privileged admin fields.
    await assertFails(
      setDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        ...baseCustomerPayload(
          'google-no-email-uid',
          'google-no-email-uid@user.naurangiabazaar.in',
        ),
        role: 'admin',
      }),
    );
    await assertFails(
      setDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        ...baseCustomerPayload(
          'google-no-email-uid',
          'google-no-email-uid@user.naurangiabazaar.in',
        ),
        adminStatus: 'active',
      }),
    );
    await assertFails(
      setDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        ...baseCustomerPayload(
          'google-no-email-uid',
          'google-no-email-uid@user.naurangiabazaar.in',
        ),
        permissions: { canApproveShops: true },
      }),
    );
    await assertFails(
      setDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        ...baseCustomerPayload(
          'google-no-email-uid',
          'google-no-email-uid@user.naurangiabazaar.in',
        ),
        assignedAreas: ['naurangia'],
      }),
    );

    // Authenticated user WITH token.email and no phone_number cannot substitute synthetic UID email.
    await assertFails(
      setDoc(
        doc(emailCustomerDb, 'users/has-email-uid'),
        baseCustomerPayload('has-email-uid', 'has-email-uid@user.naurangiabazaar.in'),
      ),
    );

    // Both Google OAuth without top-level email and empty-claims auth can create own customer profile with <uid>@user.naurangiabazaar.in.
    await assertSucceeds(
      setDoc(
        doc(googleNoEmailDb, 'users/google-no-email-uid'),
        baseCustomerPayload(
          'google-no-email-uid',
          'google-no-email-uid@user.naurangiabazaar.in',
        ),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(emptyClaimsDb, 'users/empty-claims-uid'),
        baseCustomerPayload(
          'empty-claims-uid',
          'empty-claims-uid@user.naurangiabazaar.in',
        ),
      ),
    );

    // Can update own displayName and self-delete, but cannot change email or escalate role.
    await assertSucceeds(
      updateDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        displayName: 'Updated Google Customer',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        email: 'victim@gmail.com',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(googleNoEmailDb, 'users/google-no-email-uid'), {
        role: 'admin',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(doc(googleNoEmailDb, 'users/google-no-email-uid')));
    await assertSucceeds(deleteDoc(doc(emptyClaimsDb, 'users/empty-claims-uid')));
  });

  test('delivery_boy claim, race protection, immutability, and progression rules', async () => {
    await seedBaseData();
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'users/db-one'), {
        uid: 'db-one',
        email: 'db1@test.com',
        displayName: 'Ramesh Delivery',
        phone: '9876543201',
        role: 'delivery_boy',
        shopId: null,
        isActive: true,
        areaId: 'naurangia',
        areaName: 'Naurangia',
        verificationStatus: 'approved',
        adminStatus: 'active',
        assignedAreas: ['naurangia'],
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'users/db-two'), {
        uid: 'db-two',
        email: 'db2@test.com',
        displayName: 'Suresh Delivery',
        phone: '9876543202',
        role: 'delivery_boy',
        shopId: null,
        isActive: true,
        areaId: 'naurangia',
        areaName: 'Naurangia',
        verificationStatus: 'approved',
        adminStatus: 'active',
        assignedAreas: ['naurangia'],
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'orders/ord-deliv-1'), {
        orderId: 'ord-deliv-1',
        customerUid: 'cust-uid',
        customerName: 'Customer One',
        customerPhone: '9628447343',
        shopId: 'shopA',
        shopName: 'Shop A',
        deliveryAreaId: 'naurangia',
        deliveryAreaName: 'Naurangia',
        deliveryAddress: 'Kali Mandir Road',
        landmark: 'Kali Mandir',
        deliverySlot: 'Morning 11 AM–1 PM',
        deliveryNote: 'Slot: Morning 11 AM–1 PM',
        items: [{
          productId: 'prodA1',
          productName: 'Atta',
          productNameHi: 'आटा',
          brand: 'Aashirvaad',
          unitLabel: '5 kg',
          quantity: 1,
          unitPrice: 290,
          mrp: 310,
          lineTotal: 290,
          imageUrl: '',
        }],
        subtotalAmount: 290,
        totalSavings: 20,
        deliveryFee: 15,
        totalAmount: 305,
        status: 'pending',
        paymentMethod: 'cod',
        paymentStatus: 'pending',
        upiTransactionRef: '',
        estimatedDeliveryMinutes: 45,
        deliveryBoyId: null,
        statusHistory: [{
          status: 'pending',
          note: 'Placed',
          updatedByUid: 'cust-uid',
          at: new Date().toISOString(),
        }],
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
    });

    const dbOne = testEnv.authenticatedContext('db-one', { email: 'db1@test.com' }).firestore();
    const dbTwo = testEnv.authenticatedContext('db-two', { email: 'db2@test.com' }).firestore();

    const baseHistory = [{
      status: 'pending',
      note: 'Placed',
      updatedByUid: 'cust-uid',
      at: '2027-01-01T00:00:00.000Z',
    }];
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), 'orders/ord-deliv-1'), { statusHistory: baseHistory });
    });

    // 1. Tampering with order amount/items MUST FAIL.
    await assertFails(
      updateDoc(doc(dbOne, 'orders/ord-deliv-1'), {
        deliveryBoyId: 'db-one',
        deliveryBoyName: 'Ramesh Delivery',
        deliveryBoyPhone: '9876543201',
        status: 'assigned',
        totalAmount: 1,
        acceptedAt: serverTimestamp(),
        statusHistory: [
          ...baseHistory,
          { status: 'assigned', note: 'Claimed', updatedByUid: 'db-one', at: new Date().toISOString() },
        ],
        updatedAt: serverTimestamp(),
      }),
    );

    // 2. First delivery boy accepting unassigned order in their area SUCCEEDS.
    const assignedHistory = [
      ...baseHistory,
      { status: 'assigned', note: 'Accepted by Ramesh Delivery', updatedByUid: 'db-one', at: new Date().toISOString() },
    ];
    await assertSucceeds(
      updateDoc(doc(dbOne, 'orders/ord-deliv-1'), {
        deliveryBoyId: 'db-one',
        deliveryBoyName: 'Ramesh Delivery',
        deliveryBoyPhone: '9876543201',
        status: 'assigned',
        acceptedAt: serverTimestamp(),
        statusHistory: assignedHistory,
        updatedAt: serverTimestamp(),
      }),
    );

    // 3. Second delivery boy trying to steal already-assigned order MUST FAIL.
    await assertFails(
      updateDoc(doc(dbTwo, 'orders/ord-deliv-1'), {
        deliveryBoyId: 'db-two',
        deliveryBoyName: 'Suresh Delivery',
        deliveryBoyPhone: '9876543202',
        status: 'assigned',
        acceptedAt: serverTimestamp(),
        statusHistory: [
          ...assignedHistory,
          { status: 'assigned', note: 'Steal', updatedByUid: 'db-two', at: new Date().toISOString() },
        ],
        updatedAt: serverTimestamp(),
      }),
    );

    // 4. Assigned delivery boy transitions assigned -> out_for_delivery -> delivered SUCCEEDS.
    const outHistory = [
      ...assignedHistory,
      { status: 'out_for_delivery', note: 'Out for delivery', updatedByUid: 'db-one', at: new Date().toISOString() },
    ];
    await assertSucceeds(
      updateDoc(doc(dbOne, 'orders/ord-deliv-1'), {
        status: 'out_for_delivery',
        statusHistory: outHistory,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(dbOne, 'orders/ord-deliv-1'), {
        status: 'delivered',
        paymentStatus: 'paid',
        deliveredAt: serverTimestamp(),
        statusHistory: [
          ...outHistory,
          { status: 'delivered', note: 'Delivered', updatedByUid: 'db-one', at: new Date().toISOString() },
        ],
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('6-item UPI & COD orders (deliveryBoyId: null), customer UTR submit, admin rider assign, and admin UPI settings', async () => {
    await seedBaseData();
    const custDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    const admDb = adminContext().firestore();

    // Seed 5 more approved products on shopA so all 6 items belong to shopA.
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      for (let i = 2; i <= 6; i++) {
        await setDoc(doc(db, `products/prodA${i}`), {
          productId: `prodA${i}`,
          shopId: 'shopA',
          name: `Kirana Item ${i}`,
          brand: 'Fortune',
          categoryId: 'cat-grocery',
          price: 100,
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
      }
      await setDoc(doc(db, 'users/db-assign-1'), {
        uid: 'db-assign-1',
        email: 'rider1@test.com',
        displayName: 'Vikash Rider',
        phone: '9876543288',
        role: 'delivery_boy',
        shopId: null,
        isActive: true,
        areaId: 'naurangia',
        areaName: 'Naurangia',
        verificationStatus: 'approved',
        adminStatus: 'active',
        assignedAreas: ['naurangia'],
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
    });

    const sixItems = [
      {
        productId: 'prodA1',
        productName: 'Mustard Oil',
        productNameHi: 'सरसों का तेल',
        brand: 'Fortune',
        unitLabel: '1 Litre',
        quantity: 1,
        unitPrice: 145,
        mrp: 165,
        lineTotal: 145,
        imageUrl: '',
      },
      ...[2, 3, 4, 5, 6].map((i) => ({
        productId: `prodA${i}`,
        productName: `Kirana Item ${i}`,
        productNameHi: '',
        brand: 'Fortune',
        unitLabel: '1 kg',
        quantity: 1,
        unitPrice: 100,
        mrp: 120,
        lineTotal: 100,
        imageUrl: '',
      })),
    ];
    const subtotal = 645;
    const deliveryFee = 15;
    const grandTotal = 660;

    // 1. 6-item UPI order with deliveryBoyId: null, deliveryFee: 15, status: 'pending' SUCCEEDS.
    const upiOrder = {
      orderId: 'ord-6item-upi',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      customerPhone: '9876543216',
      shopId: 'shopA',
      shopName: 'Sharma Kirana Store',
      deliveryAreaId: 'naurangia',
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Near Main Chauraha',
      landmark: 'Near Main Chauraha',
      deliverySlot: 'Morning 11 AM–1 PM',
      deliveryNote: 'Slot: Morning 11 AM–1 PM',
      items: sixItems,
      subtotalAmount: subtotal,
      totalSavings: 120,
      deliveryFee,
      totalAmount: grandTotal,
      status: 'pending',
      paymentMethod: 'upi',
      paymentStatus: 'pending',
      upiTransactionRef: '',
      estimatedDeliveryMinutes: 45,
      deliveryBoyId: null,
      statusHistory: [{
        status: 'pending',
        note: 'Order placed via Shopping List (Morning 11 AM–1 PM)',
        updatedByUid: 'active-cust-uid',
        at: '2027-01-02T07:00:00.000Z',
      }],
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
    const upiBatch = writeBatch(custDb);
    upiBatch.set(doc(custDb, 'orders/ord-6item-upi'), upiOrder);
    upiBatch.set(
      doc(custDb, 'payments/ord-6item-upi'),
      buildPaymentPayload({
        orderId: 'ord-6item-upi',
        customerUid: 'active-cust-uid',
        amount: grandTotal,
        method: 'upi',
        status: 'pending',
      }),
    );
    await assertSucceeds(upiBatch.commit());

    // 2. 6-item COD order with deliveryBoyId: null, deliveryFee: 15, status: 'pending' SUCCEEDS.
    const codOrder = {
      ...upiOrder,
      orderId: 'ord-6item-cod',
      paymentMethod: 'cod',
      paymentStatus: 'pending',
      upiTransactionRef: '',
    };
    const codBatch = writeBatch(custDb);
    codBatch.set(doc(custDb, 'orders/ord-6item-cod'), codOrder);
    codBatch.set(
      doc(custDb, 'payments/ord-6item-cod'),
      buildPaymentPayload({
        orderId: 'ord-6item-cod',
        customerUid: 'active-cust-uid',
        amount: grandTotal,
        method: 'cod',
        status: 'pending',
      }),
    );
    await assertSucceeds(codBatch.commit());

    // 3. Customer submits 12-digit UTR ONCE on pending UPI order -> SUCCEEDS.
    const utrBatch = writeBatch(custDb);
    utrBatch.update(doc(custDb, 'orders/ord-6item-upi'), {
      upiTransactionRef: '401234567890',
      paymentStatus: 'submitted',
      updatedAt: serverTimestamp(),
    });
    utrBatch.update(doc(custDb, 'payments/ord-6item-upi'), {
      upiTransactionRef: '401234567890',
      status: 'submitted',
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(utrBatch.commit());

    // 4. Second overwrite of UTR by customer MUST FAIL (paymentStatus is now 'submitted').
    const secondUtrBatch = writeBatch(custDb);
    secondUtrBatch.update(doc(custDb, 'orders/ord-6item-upi'), {
      upiTransactionRef: '999999999999',
      paymentStatus: 'submitted',
      updatedAt: serverTimestamp(),
    });
    secondUtrBatch.update(doc(custDb, 'payments/ord-6item-upi'), {
      upiTransactionRef: '999999999999',
      status: 'submitted',
      updatedAt: serverTimestamp(),
    });
    await assertFails(secondUtrBatch.commit());

    // 5. Super Admin manually assigns a delivery boy on pending order -> SUCCEEDS.
    await assertSucceeds(
      updateDoc(doc(admDb, 'orders/ord-6item-upi'), {
        deliveryBoyId: 'db-assign-1',
        deliveryBoyName: 'Vikash Rider',
        deliveryBoyPhone: '9876543288',
        status: 'assigned',
        acceptedAt: serverTimestamp(),
        statusHistory: [
          {
            status: 'pending',
            note: 'Order placed via Shopping List (Morning 11 AM–1 PM)',
            updatedByUid: 'active-cust-uid',
            at: '2027-01-02T07:00:00.000Z',
          },
          {
            status: 'assigned',
            note: 'Assigned to Vikash Rider by Super Admin',
            updatedByUid: 'admin-uid',
            at: '2027-01-02T07:05:00.000Z',
          },
        ],
        updatedAt: serverTimestamp(),
      }),
    );

    // 6. Super Admin saves adminUpiId/adminUpiName/adminUpiQrUrl in settings/public -> SUCCEEDS; customer write -> FAIL.
    await assertSucceeds(
      setDoc(
        doc(admDb, 'settings/public'),
        {
          marketName: 'NAURANGIA BAZAAR',
          tagline: 'Your Local Market, Now Digital.',
          supportPhone: '9876500000',
          supportWhatsapp: '9876500000',
          maintenanceMode: false,
          minOrderAmount: 250,
          deliveryFee: 15,
          adminUpiId: 'naurangiabazaar@ybl',
          adminUpiName: 'Naurangia Bazaar',
          adminUpiQrUrl: 'https://example.com/upi-qr.png',
          updatedAt: serverTimestamp(),
        },
        { merge: true },
      ),
    );
    await assertSucceeds(getDoc(doc(custDb, 'settings/public')));
    await assertFails(
      updateDoc(doc(custDb, 'settings/public'), {
        adminUpiId: 'hacker@upi',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Multi-shop split checkout: 2 sequential orders for shopA (fee=15) and shopB (fee=0)', async () => {
    await seedBaseData();
    const custDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();

    // 1st split order: shopA (deliveryFee: 15, total: 160)
    const order1 = {
      orderId: 'ord-split-shopA',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      customerPhone: '9876543216',
      shopId: 'shopA',
      shopName: 'Sharma Kirana Store',
      deliveryAreaId: 'naurangia',
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Kali Mandir Road',
      landmark: 'Kali Mandir',
      deliverySlot: 'Morning 11 AM–1 PM',
      deliveryNote: 'Slot: Morning 11 AM–1 PM',
      items: [{
        productId: 'prodA1',
        productName: 'Mustard Oil',
        productNameHi: 'सरसों का तेल',
        brand: 'Fortune',
        unitLabel: '1 Litre',
        quantity: 1,
        unitPrice: 145,
        mrp: 165,
        lineTotal: 145,
        imageUrl: '',
      }],
      subtotalAmount: 145,
      totalSavings: 20,
      deliveryFee: 15,
      totalAmount: 160,
      status: 'pending',
      paymentMethod: 'upi',
      paymentStatus: 'pending',
      upiTransactionRef: '',
      estimatedDeliveryMinutes: 45,
      deliveryBoyId: null,
      statusHistory: [{
        status: 'pending',
        note: 'Order placed via Shopping List (Morning 11 AM–1 PM)',
        updatedByUid: 'active-cust-uid',
        at: '2027-01-02T09:00:00.000Z',
      }],
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
    const batch1 = writeBatch(custDb);
    batch1.set(doc(custDb, 'orders/ord-split-shopA'), order1);
    batch1.set(
      doc(custDb, 'payments/ord-split-shopA'),
      buildPaymentPayload({
        orderId: 'ord-split-shopA',
        customerUid: 'active-cust-uid',
        shopId: 'shopA',
        amount: 160,
        method: 'upi',
        status: 'pending',
      }),
    );
    await assertSucceeds(batch1.commit());

    // 2nd split order: shopB (deliveryFee: 0, total: 142)
    const order2 = {
      orderId: 'ord-split-shopB',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      customerPhone: '9876543216',
      shopId: 'shopB',
      shopName: 'Verma General Store',
      deliveryAreaId: 'naurangia',
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Kali Mandir Road',
      landmark: 'Kali Mandir',
      deliverySlot: 'Morning 11 AM–1 PM',
      deliveryNote: 'Slot: Morning 11 AM–1 PM',
      items: [{
        productId: 'prodB1',
        productName: 'Mustard Oil',
        productNameHi: '',
        brand: 'Fortune',
        unitLabel: '1 Litre',
        quantity: 1,
        unitPrice: 142,
        mrp: 165,
        lineTotal: 142,
        imageUrl: '',
      }],
      subtotalAmount: 142,
      totalSavings: 23,
      deliveryFee: 0,
      totalAmount: 142,
      status: 'pending',
      paymentMethod: 'upi',
      paymentStatus: 'pending',
      upiTransactionRef: '',
      estimatedDeliveryMinutes: 45,
      deliveryBoyId: null,
      statusHistory: [{
        status: 'pending',
        note: 'Order placed via Shopping List (Morning 11 AM–1 PM)',
        updatedByUid: 'active-cust-uid',
        at: '2027-01-02T09:00:01.000Z',
      }],
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
    const batch2 = writeBatch(custDb);
    batch2.set(doc(custDb, 'orders/ord-split-shopB'), order2);
    batch2.set(
      doc(custDb, 'payments/ord-split-shopB'),
      buildPaymentPayload({
        orderId: 'ord-split-shopB',
        customerUid: 'active-cust-uid',
        shopId: 'shopB',
        amount: 142,
        method: 'upi',
        status: 'pending',
      }),
    );
    await assertSucceeds(batch2.commit());
  });

  test('4-item Home Delivery UPI order (₹250 + ₹15 = ₹265) with real HTTPS imageUrls & 67KB adminUpiQrUrl save/readback', async () => {
    await seedBaseData();
    const custDb = customerContext('active-cust-uid', 'activecust@gmail.com').firestore();
    const admDb = adminContext().firestore();

    // Seed Home Delivery shop + exact live products (including real HTTPS thumbnail URLs).
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'shops/WK8PvZlS18LLiIRAGVgE'), {
        shopId: 'WK8PvZlS18LLiIRAGVgE',
        name: 'Home Delivery',
        nameHi: 'घर बैठे सामान मंगाए',
        ownerName: 'Naurangia Bazaar',
        phone: '9628447343',
        whatsapp: '7237042303',
        address: 'Naurangiabazaar',
        isOpen: true,
        isApproved: true,
        isActive: true,
        sellerUid: null,
        areaId: 'naurangia',
        areaName: 'NAURANGIA',
        verificationStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'products/hd_46b1ed450e69081dab'), {
        productId: 'hd_46b1ed450e69081dab',
        shopId: 'WK8PvZlS18LLiIRAGVgE',
        name: 'Hair Rubber Bands & Clips - Tic-Tac / Clutcher Clip',
        nameHi: 'रबर बैंड / हेयर क्लिप (Tic-Tac / Clutcher Clip)',
        brand: 'Local',
        categoryId: 'cat-grocery',
        price: 15,
        mrp: 20,
        quantity: 1,
        unit: 'pcs',
        stockStatus: 'in_stock',
        imageUrl: 'https://naurangia-bazaar.pages.dev/images/thumb/subcat_hair_accessories.jpg',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'products/hd_56ebca9a6b666dae7c'), {
        productId: 'hd_56ebca9a6b666dae7c',
        shopId: 'WK8PvZlS18LLiIRAGVgE',
        name: '2-Pin / 3-Pin Plug Top - 6 Amp Standard',
        nameHi: 'बिजली प्लग (6 Amp Standard)',
        brand: 'Local',
        categoryId: 'cat-hardware',
        price: 25,
        mrp: 30,
        quantity: 1,
        unit: 'pcs',
        stockStatus: 'in_stock',
        imageUrl: 'https://naurangia-bazaar.pages.dev/images/thumb/subcat_small_electrical_repair.jpg',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus: 'approved',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
    });

    // 1. Exact 4-item Home Delivery UPI order (₹250 + ₹15 = ₹265) with real HTTPS imageUrls MUST SUCCEED.
    const hdUpiOrder = {
      orderId: 'ord-hd-4item-upi',
      customerUid: 'active-cust-uid',
      customerName: 'Ravi Kumar',
      customerPhone: '9628447343',
      shopId: 'WK8PvZlS18LLiIRAGVgE',
      shopName: 'Home Delivery',
      deliveryAreaId: 'naurangia',
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Kali Mandir ke paas, Ward 4',
      landmark: 'Kali Mandir ke paas, Ward 4',
      deliverySlot: 'Morning 11 AM–1 PM',
      deliveryNote: 'Slot: Morning 11 AM–1 PM',
      items: [
        {
          productId: 'hd_46b1ed450e69081dab',
          productName: 'Hair Rubber Bands & Clips - Tic-Tac / Clutcher Clip',
          productNameHi: 'रबर बैंड / हेयर क्लिप (Tic-Tac / Clutcher Clip)',
          brand: 'Local',
          unitLabel: '1 pcs',
          quantity: 1,
          unitPrice: 15,
          mrp: 20,
          lineTotal: 15,
          imageUrl: 'https://naurangia-bazaar.pages.dev/images/thumb/subcat_hair_accessories.jpg',
        },
        {
          productId: 'hd_56ebca9a6b666dae7c',
          productName: '2-Pin / 3-Pin Plug Top - 6 Amp Standard',
          productNameHi: 'बिजली प्लग (6 Amp Standard)',
          brand: 'Local',
          unitLabel: '1 pcs',
          quantity: 1,
          unitPrice: 25,
          mrp: 30,
          lineTotal: 25,
          imageUrl: 'https://naurangia-bazaar.pages.dev/images/thumb/subcat_small_electrical_repair.jpg',
        },
        {
          productId: 'hd_extra_3',
          productName: 'Detergent Bar',
          productNameHi: '',
          brand: 'Local',
          unitLabel: '1 pcs',
          quantity: 1,
          unitPrice: 100,
          mrp: 110,
          lineTotal: 100,
          imageUrl: 'https://naurangia-bazaar.pages.dev/images/thumb/subcat_detergent.jpg',
        },
        {
          productId: 'hd_extra_4',
          productName: 'Cooking Oil',
          productNameHi: '',
          brand: 'Local',
          unitLabel: '1 litre',
          quantity: 1,
          unitPrice: 110,
          mrp: 120,
          lineTotal: 110,
          imageUrl: 'https://naurangia-bazaar.pages.dev/images/thumb/subcat_oil.jpg',
        },
      ],
      subtotalAmount: 250,
      totalSavings: 30,
      deliveryFee: 15,
      totalAmount: 265,
      status: 'pending',
      paymentMethod: 'upi',
      paymentStatus: 'pending',
      upiTransactionRef: '',
      estimatedDeliveryMinutes: 45,
      deliveryBoyId: null,
      statusHistory: [{
        status: 'pending',
        note: 'Order placed via Shopping List (Morning 11 AM–1 PM)',
        updatedByUid: 'active-cust-uid',
        at: '2027-01-02T10:30:00.000Z',
      }],
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
    const hdBatch = writeBatch(custDb);
    hdBatch.set(doc(custDb, 'orders/ord-hd-4item-upi'), hdUpiOrder);
    hdBatch.set(
      doc(custDb, 'payments/ord-hd-4item-upi'),
      buildPaymentPayload({
        orderId: 'ord-hd-4item-upi',
        customerUid: 'active-cust-uid',
        shopId: 'WK8PvZlS18LLiIRAGVgE',
        amount: 265,
        method: 'upi',
        status: 'pending',
      }),
    );
    await assertSucceeds(hdBatch.commit());

    // 2. Super Admin saves adminUpiId + adminUpiName + ~67KB JPEG base64 QR to BOTH
    //    settings/public and settings/ui_controls; Customer can read both back.
    const qrBase64 = 'data:image/jpeg;base64,' + 'A'.repeat(66900);
    await assertSucceeds(
      setDoc(
        doc(admDb, 'settings/public'),
        {
          marketName: 'NAURANGIA BAZAAR',
          tagline: 'Your Local Market, Now Digital.',
          supportPhone: '9628447343',
          supportWhatsapp: '9628447343',
          maintenanceMode: false,
          minOrderAmount: 250,
          deliveryFee: 15,
          adminUpiId: '9628447343-1@mbkns',
          adminUpiName: 'Naurangia Bazaar',
          adminUpiQrUrl: qrBase64,
          updatedAt: serverTimestamp(),
        },
        { merge: true },
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(admDb, 'settings/ui_controls'),
        {
          configVersion: 12,
          updatedByUid: 'admin-uid',
          global: {
            minOrderAmount: 250,
            deliveryFee: 15,
            adminUpiId: '9628447343-1@mbkns',
            adminUpiName: 'Naurangia Bazaar',
            adminUpiQrUrl: qrBase64,
          },
          customer: {},
          seller: {},
          overrides: {},
          updatedAt: serverTimestamp(),
        },
      ),
    );
    const pubSnap = await assertSucceeds(getDoc(doc(custDb, 'settings/public')));
    expect(pubSnap.data().adminUpiId).toBe('9628447343-1@mbkns');
    expect(pubSnap.data().adminUpiQrUrl.length).toBe(qrBase64.length);
    const uiSnap = await assertSucceeds(getDoc(doc(custDb, 'settings/ui_controls')));
    expect(uiSnap.data().global.adminUpiId).toBe('9628447343-1@mbkns');
  });
});

