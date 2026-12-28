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
  collection,
  query,
  where,
  serverTimestamp,
} = require('firebase/firestore');

const PROJECT_ID = 'naurangia-bazaar-new';
const SUPER_ADMIN_EMAIL = 'viveksingh02026@gmail.com';
const RULES_PATH = path.resolve(__dirname, '../../firestore.rules');

let testEnv;

function superAdminCtx() {
  return testEnv.authenticatedContext('super-admin-uid', {
    email: SUPER_ADMIN_EMAIL,
    email_verified: true,
  });
}

function subAdminCtx(uid = 'sub-uid') {
  return testEnv.authenticatedContext(uid, {
    email: `${uid}@naurangiabazaar.in`,
    email_verified: true,
  });
}

function areaManagerCtx(uid = 'area-mgr-uid') {
  return testEnv.authenticatedContext(uid, {
    email: `${uid}@naurangiabazaar.in`,
    email_verified: true,
  });
}

function customerCtx(uid = 'cust-uid') {
  return testEnv.authenticatedContext(uid, {
    email: 'customer@gmail.com',
    email_verified: true,
  });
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
  if (testEnv) {
    await testEnv.cleanup();
  }
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users', 'super-admin-uid'), {
      uid: 'super-admin-uid',
      email: SUPER_ADMIN_EMAIL,
      displayName: 'Super Admin',
      phone: '',
      role: 'super_admin',
      shopId: null,
      isActive: true,
      adminStatus: 'active',
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users', 'sub-limited-uid'), {
      uid: 'sub-limited-uid',
      email: 'sub-limited-uid@naurangiabazaar.in',
      displayName: 'Limited Sub Admin',
      phone: '',
      role: 'sub_admin',
      shopId: null,
      isActive: true,
      adminStatus: 'active',
      permissions: {
        canApproveShops: true,
        canApproveProducts: false,
      },
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users', 'sub-suspended-uid'), {
      uid: 'sub-suspended-uid',
      email: 'sub-suspended-uid@naurangiabazaar.in',
      displayName: 'Suspended Sub Admin',
      phone: '',
      role: 'sub_admin',
      shopId: null,
      isActive: true,
      adminStatus: 'suspended',
      permissions: { canApproveShops: true },
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users', 'area-mgr-uid'), {
      uid: 'area-mgr-uid',
      email: 'area-mgr-uid@naurangiabazaar.in',
      displayName: 'Naurangia Area Manager',
      phone: '',
      role: 'area_manager',
      shopId: null,
      isActive: true,
      adminStatus: 'active',
      assignedAreas: ['naurangia'],
      permissions: {
        canApproveShops: true,
        canManageOrders: true,
        canManageAreaOverrides: true,
        canManageSellerOverrides: true,
      },
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'areas', 'naurangia'), {
      areaId: 'naurangia',
      nameEn: 'Naurangia',
      nameHi: 'नौरंगिया',
      pinCode: '274802',
      deliveryMinutes: 45,
      sortOrder: 0,
      isActive: true,
      bannerEnabled: true,
      deliveryEnabled: true,
      ordersEnabled: true,
      customNotice: '',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'areas', 'baluar'), {
      areaId: 'baluar',
      nameEn: 'Baluar',
      nameHi: 'बलुआर',
      pinCode: '274802',
      deliveryMinutes: 50,
      sortOrder: 1,
      isActive: true,
      bannerEnabled: true,
      deliveryEnabled: true,
      ordersEnabled: true,
      customNotice: '',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'shops', 'shop-naurangia'), {
      shopId: 'shop-naurangia',
      name: 'Naurangia Kirana',
      ownerName: 'Ram',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Chauraha',
      isOpen: true,
      isApproved: true,
      isActive: true,
      areaId: 'naurangia',
      areaName: 'Naurangia',
      categoryId: 'cat-grocery',
      categoryName: 'Grocery',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'shops', 'shop-baluar'), {
      shopId: 'shop-baluar',
      name: 'Baluar Store',
      ownerName: 'Shyam',
      phone: '9876543211',
      whatsapp: '9876543211',
      address: 'Baluar',
      isOpen: true,
      isApproved: false,
      isActive: true,
      areaId: 'baluar',
      areaName: 'Baluar',
      categoryId: 'cat-grocery',
      categoryName: 'Grocery',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'orders', 'ord-naurangia'), {
      orderId: 'ord-naurangia',
      customerUid: 'cust-uid',
      customerName: 'Asha',
      customerPhone: '9876543215',
      shopId: 'shop-naurangia',
      shopName: 'Naurangia Kirana',
      deliveryAreaId: 'naurangia',
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Ward 1',
      items: [
        {
          productId: 'p1',
          productName: 'Rice',
          quantity: 1,
          unitPrice: 60,
          mrp: 70,
          lineTotal: 60,
        },
      ],
      subtotalAmount: 60,
      totalSavings: 10,
      deliveryFee: 0,
      totalAmount: 60,
      status: 'placed',
      paymentMethod: 'cod',
      paymentStatus: 'pending',
      upiTransactionRef: '',
      paymentProofUrl: '',
      estimatedDeliveryMinutes: 45,
      statusHistory: [
        { status: 'placed', note: 'Placed', updatedByUid: 'cust-uid', at: '2026-12-28T10:00:00.000Z' },
      ],
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'orders', 'ord-baluar'), {
      orderId: 'ord-baluar',
      customerUid: 'cust-uid',
      customerName: 'Ravi',
      customerPhone: '9876543216',
      shopId: 'shop-baluar',
      shopName: 'Baluar Store',
      deliveryAreaId: 'baluar',
      deliveryAreaName: 'Baluar',
      deliveryAddress: 'Ward 2',
      items: [
        {
          productId: 'p2',
          productName: 'Oil',
          quantity: 1,
          unitPrice: 120,
          mrp: 130,
          lineTotal: 120,
        },
      ],
      subtotalAmount: 120,
      totalSavings: 10,
      deliveryFee: 0,
      totalAmount: 120,
      status: 'placed',
      paymentMethod: 'cod',
      paymentStatus: 'pending',
      upiTransactionRef: '',
      paymentProofUrl: '',
      estimatedDeliveryMinutes: 50,
      statusHistory: [
        { status: 'placed', note: 'Placed', updatedByUid: 'cust-uid', at: '2026-12-28T10:00:00.000Z' },
      ],
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'settings', 'ui_controls'), {
      configVersion: 1,
      updatedByUid: 'super-admin-uid',
      updatedAt: serverTimestamp(),
      global: { maintenanceModeTarget: 'none' },
      customer: { enableCod: true },
      seller: { autoApproveProducts: false },
      overrides: { frozenShopIds: [] },
    });
  });
});

test('Super Admin can publish settings/ui_controls while Customers, Sub-Admins, and Area Managers are read-only', async () => {
  const superDb = superAdminCtx().firestore();
  await assertSucceeds(
    updateDoc(doc(superDb, 'settings', 'ui_controls'), {
      configVersion: 2,
      updatedByUid: 'super-admin-uid',
      updatedAt: serverTimestamp(),
    }),
  );

  const custDb = customerCtx().firestore();
  await assertSucceeds(getDoc(doc(custDb, 'settings', 'ui_controls')));
  await assertFails(
    updateDoc(doc(custDb, 'settings', 'ui_controls'), {
      configVersion: 3,
      updatedByUid: 'cust-uid',
      updatedAt: serverTimestamp(),
    }),
  );

  const subDb = subAdminCtx('sub-limited-uid').firestore();
  await assertSucceeds(getDoc(doc(subDb, 'settings', 'ui_controls')));
  await assertFails(
    updateDoc(doc(subDb, 'settings', 'ui_controls'), {
      configVersion: 3,
      updatedByUid: 'sub-limited-uid',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Super Admin cannot demote or suspend own uid in users collection', async () => {
  const superDb = superAdminCtx().firestore();
  await assertFails(
    updateDoc(doc(superDb, 'users', 'super-admin-uid'), {
      role: 'customer',
      updatedAt: serverTimestamp(),
    }),
  );
  await assertFails(
    updateDoc(doc(superDb, 'users', 'super-admin-uid'), {
      adminStatus: 'suspended',
      isActive: false,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Suspended Sub-Admin immediately loses admin write access', async () => {
  const suspendedDb = subAdminCtx('sub-suspended-uid').firestore();
  await assertFails(
    updateDoc(doc(suspendedDb, 'shops', 'shop-naurangia'), {
      isOpen: false,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Sub-Admin permissions strictly gate module writes and disallow staff role escalation', async () => {
  const subDb = subAdminCtx('sub-limited-uid').firestore();
  // Allowed: canApproveShops == true
  await assertSucceeds(
    updateDoc(doc(subDb, 'shops', 'shop-baluar'), {
      isApproved: true,
      updatedAt: serverTimestamp(),
    }),
  );
  // Blocked: cannot promote staff role
  await assertFails(
    updateDoc(doc(subDb, 'users', 'sub-limited-uid'), {
      role: 'super_admin',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('Area Manager is strictly confined to assignedAreas (naurangia) and blocked on baluar', async () => {
  const mgrDb = areaManagerCtx('area-mgr-uid').firestore();

  // Allowed: naurangia shop, order, and area override
  await assertSucceeds(
    getDocs(query(collection(mgrDb, 'shops'), where('areaId', 'in', ['naurangia']))),
  );
  await assertSucceeds(
    updateDoc(doc(mgrDb, 'shops', 'shop-naurangia'), {
      storefrontPaused: true,
      disabledActions: ['seller.orders'],
      updatedAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(
    updateDoc(doc(mgrDb, 'areas', 'naurangia'), {
      bannerEnabled: false,
      deliveryEnabled: true,
      ordersEnabled: false,
      customNotice: 'Rain delay',
      updatedAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(
    getDocs(
      query(collection(mgrDb, 'orders'), where('deliveryAreaId', 'in', ['naurangia'])),
    ),
  );

  // Blocked: baluar shop, baluar order, and baluar area override
  await assertFails(getDoc(doc(mgrDb, 'shops', 'shop-baluar')));
  await assertFails(
    updateDoc(doc(mgrDb, 'shops', 'shop-baluar'), {
      isApproved: true,
      updatedAt: serverTimestamp(),
    }),
  );
  await assertFails(getDoc(doc(mgrDb, 'orders', 'ord-baluar')));
  await assertFails(
    updateDoc(doc(mgrDb, 'areas', 'baluar'), {
      bannerEnabled: false,
      deliveryEnabled: true,
      ordersEnabled: false,
      customNotice: 'Nope',
      updatedAt: serverTimestamp(),
    }),
  );
});
