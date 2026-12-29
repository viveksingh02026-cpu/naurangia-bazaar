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
  collectionGroup,
  query,
  where,
  writeBatch,
  serverTimestamp,
} = require('firebase/firestore');

const PROJECT_ID = 'naurangia-bazaar-new';
const ADMIN_EMAIL = 'viveksingh02026@gmail.com';
const RULES_PATH = path.resolve(__dirname, '../../firestore.rules');

let testEnv;

function adminCtx() {
  return testEnv.authenticatedContext('admin-uid', {
    email: ADMIN_EMAIL,
    email_verified: true,
  });
}

function sellerCtx(uid = 'seller-a-uid', email = 'sellera@shop.in') {
  return testEnv.authenticatedContext(uid, {
    email,
    email_verified: true,
  });
}

function customerCtx() {
  return testEnv.authenticatedContext('cust-1', {
    email: 'cust1@gmail.com',
    email_verified: true,
  });
}

function validJobPayload(jobId, shopId = 'shopA', sellerUid = 'seller-a-uid') {
  return {
    jobId,
    sellerUid,
    shopId,
    status: 'UPLOADED',
    sourceType: 'csv',
    files: [
      {
        fileId: 'f1',
        originalName: 'catalog.csv',
        sanitizedName: 'catalog.csv',
        detectedMimeType: 'text/csv',
        extension: 'csv',
        sizeBytes: 120,
        storagePath: `shops/${shopId}/imports/${jobId}/raw/catalog.csv`,
        kind: 'document',
      },
    ],
    totalItems: 0,
    draftCount: 0,
    confirmedCount: 0,
    approvedCount: 0,
    publishedCount: 0,
    rejectedCount: 0,
    needsCorrectionCount: 0,
    missingInfoCount: 0,
    duplicateAlertCount: 0,
    retryCount: 0,
    maxRetries: 3,
    sellerNotes: 'Initial batch',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function seededItemPayload(itemId, jobId, shopId = 'shopA', status = 'DRAFT') {
  return {
    itemId,
    jobId,
    sellerUid: 'seller-a-uid',
    shopId,
    status,
    name: 'Sharbati Atta',
    nameHi: 'शरबती आटा',
    brand: 'Aashirvaad',
    categoryId: 'cat-1',
    price: 245,
    mrp: 280,
    discountPercent: 13,
    quantity: 5,
    unit: 'kg',
    availableStockCount: 25,
    stockStatus: 'in_stock',
    description: 'Whole wheat atta 5kg',
    comparisonKey: 'aashirvaad_sharbati-atta_5_kg',
    originalImagePaths: ['shops/shopA/imports/job1/original-images/img1/atta.jpg'],
    originalImageUrls: ['https://example.com/orig.jpg'],
    enhancedImagePath: 'shops/shopA/imports/job1/enhanced-images/item1/clean.webp',
    enhancedImageUrl: 'https://example.com/clean.webp',
    selectedImageMode: 'enhanced',
    imageEnhancementStatus: 'done',
    missingFields: [],
    validationErrors: [],
    duplicateCandidates: [],
    sellerConfirmed: false,
    adminApproved: false,
    adminNote: '',
    publishedProductId: '',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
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
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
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
    await setDoc(doc(db, 'users/seller-b-uid'), {
      uid: 'seller-b-uid',
      email: 'sellerb@shop.in',
      displayName: 'Seller B',
      phone: '9876543211',
      role: 'seller',
      shopId: 'shopB',
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'users/cust-1'), {
      uid: 'cust-1',
      email: 'cust1@gmail.com',
      displayName: 'Customer One',
      phone: '9876543212',
      role: 'customer',
      shopId: null,
      isActive: true,
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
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
      address: 'Naurangia',
      isOpen: true,
      isApproved: true,
      isActive: true,
      sellerUid: 'seller-b-uid',
      verificationStatus: 'approved',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await setDoc(doc(db, 'product_import_jobs/job1'), {
      ...validJobPayload('job1', 'shopA', 'seller-a-uid'),
      status: 'DRAFT',
      totalItems: 1,
      draftCount: 1,
    });
    await setDoc(
      doc(db, 'product_import_jobs/job1/items/item1'),
      seededItemPayload('item1', 'job1', 'shopA', 'DRAFT'),
    );
    await setDoc(
      doc(db, 'product_import_jobs/job1/items/itemPending'),
      seededItemPayload('itemPending', 'job1', 'shopA', 'PENDING_ADMIN_REVIEW'),
    );
    await setDoc(doc(db, 'ai_usage_quotas/shopA'), {
      shopId: 'shopA',
      dayKey: '2026-12-25',
      jobsToday: 1,
      aiItemsToday: 2,
      enhancementsToday: 1,
    });
    await setDoc(doc(db, 'ai_monthly_usage/2026-12'), {
      monthKey: '2026-12',
      totalCostUsd: 0.01,
    });
    await setDoc(doc(db, 'ai_extraction_cache/hash1'), {
      response: {},
    });
  });
});

afterAll(async () => {
  await testEnv.cleanup();
});

describe('Naurangia Bazaar AI Assistant Firestore Security Rules', () => {
  test('Seller authorization: Seller A can create own UPLOADED job and edit draft item, blocked from Seller B and Customers', async () => {
    const dbA = sellerCtx('seller-a-uid', 'sellera@shop.in').firestore();
    const dbB = sellerCtx('seller-b-uid', 'sellerb@shop.in').firestore();
    const dbCust = customerCtx().firestore();

    await assertSucceeds(
      setDoc(
        doc(dbA, 'product_import_jobs/jobNew'),
        validJobPayload('jobNew', 'shopA', 'seller-a-uid'),
      ),
    );

    // Cross-shop create & read blocked
    await assertFails(
      setDoc(
        doc(dbA, 'product_import_jobs/jobEvil'),
        validJobPayload('jobEvil', 'shopB', 'seller-a-uid'),
      ),
    );
    await assertFails(getDoc(doc(dbB, 'product_import_jobs/job1')));
    await assertFails(getDoc(doc(dbCust, 'product_import_jobs/job1')));

    // Seller cannot create items directly (must come from trusted backend extraction)
    await assertFails(
      setDoc(
        doc(dbA, 'product_import_jobs/job1/items/forgedItem'),
        seededItemPayload('forgedItem', 'job1', 'shopA', 'PUBLISHED'),
      ),
    );

    // Seller A can edit valid draft item & mark SELLER_CONFIRMED with confirmedAt
    await assertSucceeds(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        price: 239,
        sellerConfirmed: true,
        status: 'SELLER_CONFIRMED',
        confirmedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller A can unconfirm (leaving stale confirmedAt untouched or deleting it)
    await assertSucceeds(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        sellerConfirmed: false,
        status: 'DRAFT',
        updatedAt: serverTimestamp(),
      }),
    );

    // Simulate Admin requesting corrections while old confirmedAt remains, then Seller A edits & re-confirms
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(
        doc(ctx.firestore(), 'product_import_jobs/job1/items/itemNeedsFix'),
        {
          ...seededItemPayload('itemNeedsFix', 'job1', 'shopA', 'NEEDS_CORRECTION'),
          confirmedAt: serverTimestamp(),
        },
      );
    });
    await assertSucceeds(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/itemNeedsFix'), {
        price: 245,
        sellerConfirmed: false,
        status: 'DRAFT',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/itemNeedsFix'), {
        price: 249,
        sellerConfirmed: true,
        status: 'SELLER_CONFIRMED',
        confirmedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller A cannot forge confirmedAt while unconfirmed
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        sellerConfirmed: false,
        status: 'DRAFT',
        confirmedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller A cannot delete job or item
    await assertFails(deleteDoc(doc(dbA, 'product_import_jobs/job1')));
    await assertFails(deleteDoc(doc(dbA, 'product_import_jobs/job1/items/item1')));
  });

  test('Privilege escalation blocked: Sellers cannot approve/publish or tamper with immutable original image URLs & AI fields', async () => {
    const dbA = sellerCtx('seller-a-uid', 'sellera@shop.in').firestore();

    // Seller cannot approve or publish directly
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        status: 'APPROVED',
        adminApproved: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        status: 'PUBLISHED',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        status: 'PENDING_ADMIN_REVIEW',
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller cannot overwrite original image reference or enhanced URL
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        originalImageUrls: ['https://attacker.com/fake.png'],
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller cannot set invalid price <= 0
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/job1/items/item1'), {
        price: 0,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('Admin read queue, AI config write, audit log immutability, and server-only quotas/cache', async () => {
    const dbAdmin = adminCtx().firestore();
    const dbA = sellerCtx('seller-a-uid', 'sellera@shop.in').firestore();
    const dbCust = customerCtx().firestore();

    // Admin can query collectionGroup('items') review queue; seller & customer cannot
    await assertSucceeds(
      getDocs(
        query(
          collectionGroup(dbAdmin, 'items'),
          where('status', '==', 'PENDING_ADMIN_REVIEW'),
        ),
      ),
    );
    await assertFails(
      getDocs(
        query(
          collectionGroup(dbA, 'items'),
          where('status', '==', 'PENDING_ADMIN_REVIEW'),
        ),
      ),
    );
    await assertFails(
      getDocs(
        query(
          collectionGroup(dbCust, 'items'),
          where('status', '==', 'PENDING_ADMIN_REVIEW'),
        ),
      ),
    );

    // Admin can configure AI budget & quota limits; Seller can read ai_config; Customer cannot
    await assertSucceeds(
      setDoc(doc(dbAdmin, 'settings/ai_config'), {
        enabled: true,
        monthlyBudgetUsd: 15,
        maxSellerDailyJobs: 12,
        maxSellerDailyAiItems: 200,
        maxSellerDailyEnhancements: 50,
        enableNanoBananaEnhance: true,
        textModel: 'gemini-helium',
        imageModel: 'gemini-nano-banana-3',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(getDoc(doc(dbA, 'settings/ai_config')));
    await assertFails(getDoc(doc(dbCust, 'settings/ai_config')));
    await assertFails(
      updateDoc(doc(dbA, 'settings/ai_config'), {
        monthlyBudgetUsd: 9999,
        updatedAt: serverTimestamp(),
      }),
    );

    // Seller can write item_edited audit log for own item, CANNOT spoof actorRole, status, or AI metrics
    await assertSucceeds(
      setDoc(doc(dbA, 'product_audit_logs/logA1'), {
        logId: 'logA1',
        jobId: 'job1',
        itemId: 'item1',
        shopId: 'shopA',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'item_edited',
        fromStatus: 'DRAFT',
        toStatus: 'DRAFT',
        details: 'Updated price manually',
        timestamp: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(dbA, 'product_audit_logs/logFakeStatus'), {
        logId: 'logFakeStatus',
        jobId: 'job1',
        itemId: 'item1',
        shopId: 'shopA',
        actorUid: 'seller-a-uid',
        actorRole: 'seller',
        action: 'item_edited',
        fromStatus: 'APPROVED',
        toStatus: 'PUBLISHED',
        estimatedCostUsd: 9999,
        details: 'Spoofed status/cost',
        timestamp: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(dbA, 'product_audit_logs/logFakeAdmin'), {
        logId: 'logFakeAdmin',
        jobId: 'job1',
        itemId: 'item1',
        shopId: 'shopA',
        actorUid: 'seller-a-uid',
        actorRole: 'admin',
        action: 'admin_approve',
        fromStatus: 'DRAFT',
        toStatus: 'PUBLISHED',
        details: 'Spoof',
        timestamp: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(dbAdmin, 'product_audit_logs/logA1')));

    // Seller cannot forge AI provenance fields on products/{productId}
    await assertFails(
      setDoc(doc(dbA, 'products/prodForgeAi'), {
        productId: 'prodForgeAi',
        shopId: 'shopA',
        name: 'Fake AI Product',
        brand: 'Brand',
        categoryId: 'cat-1',
        price: 100,
        quantity: 1,
        unit: 'kg',
        stockStatus: 'in_stock',
        imageUrl: '',
        aiSourceJobId: 'job1',
        isActive: true,
        isModeratedBlocked: false,
        shopPublic: true,
        approvalStatus: 'pending',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Server-only quotas & extraction cache deny client writes / cache reads
    await assertSucceeds(getDoc(doc(dbA, 'ai_usage_quotas/shopA')));
    await assertFails(
      updateDoc(doc(dbA, 'ai_usage_quotas/shopA'), { jobsToday: 0 }),
    );
    await assertFails(getDoc(doc(dbA, 'ai_monthly_usage/2026-12')));
    await assertSucceeds(getDoc(doc(dbAdmin, 'ai_monthly_usage/2026-12')));
    await assertFails(getDoc(doc(dbAdmin, 'ai_extraction_cache/hash1')));
  });

  test('Spark-mode draft creation, seller submit for review, and admin approve & publish', async () => {
    const dbA = sellerCtx('seller-a-uid', 'sellera@shop.in').firestore();
    const dbB = sellerCtx('seller-b-uid', 'sellerb@shop.in').firestore();
    const dbAdmin = adminCtx().firestore();

    // 1. Seller A creates Spark-mode DRAFT job + extracted DRAFT item + ai_extracted audit log in a batch
    const batchCreate = writeBatch(dbA);
    batchCreate.set(doc(dbA, 'product_import_jobs/jobSpark'), {
      ...validJobPayload('jobSpark', 'shopA', 'seller-a-uid'),
      status: 'DRAFT',
      sourceType: 'chat',
      files: [],
      totalItems: 1,
      draftCount: 1,
      aiModelUsed: 'gemini-2.5-flash',
      estimatedTokens: 320,
      estimatedCostUsd: 0.001,
      errorMessage: '',
      adminReviewNote: '',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    batchCreate.set(
      doc(dbA, 'product_import_jobs/jobSpark/items/itemSpark1'),
      seededItemPayload('itemSpark1', 'jobSpark', 'shopA', 'DRAFT'),
    );
    batchCreate.set(doc(dbA, 'product_audit_logs/logSparkExtract'), {
      logId: 'logSparkExtract',
      jobId: 'jobSpark',
      shopId: 'shopA',
      actorUid: 'seller-a-uid',
      actorRole: 'seller',
      action: 'ai_extracted',
      fromStatus: '',
      toStatus: 'DRAFT',
      details: 'Worker extracted 1 draft product',
      timestamp: serverTimestamp(),
    });
    await assertSucceeds(batchCreate.commit());

    // Negative: Seller cannot create DRAFT job with approvedCount > 0 or forged adminReviewNote
    await assertFails(
      setDoc(doc(dbA, 'product_import_jobs/jobSparkEvil'), {
        ...validJobPayload('jobSparkEvil', 'shopA', 'seller-a-uid'),
        status: 'DRAFT',
        approvedCount: 1,
        adminReviewNote: 'Pre-approved',
      }),
    );

    // Negative: Seller B cannot create item inside Seller A's job
    await assertFails(
      setDoc(
        doc(dbB, 'product_import_jobs/jobSpark/items/evilItemB'),
        seededItemPayload('evilItemB', 'jobSpark', 'shopB', 'DRAFT'),
      ),
    );

    // 2. Seller A confirms and submits item + job + audit log + admin approval notification
    const batchSubmit = writeBatch(dbA);
    batchSubmit.update(
      doc(dbA, 'product_import_jobs/jobSpark/items/itemSpark1'),
      {
        price: 250,
        sellerConfirmed: true,
        status: 'PENDING_ADMIN_REVIEW',
        validationErrors: [],
        confirmedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      },
    );
    batchSubmit.update(doc(dbA, 'product_import_jobs/jobSpark'), {
      status: 'PENDING_ADMIN_REVIEW',
      draftCount: 0,
      confirmedCount: 1,
      confirmedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    batchSubmit.set(doc(dbA, 'product_audit_logs/logSparkSubmit'), {
      logId: 'logSparkSubmit',
      jobId: 'jobSpark',
      shopId: 'shopA',
      actorUid: 'seller-a-uid',
      actorRole: 'seller',
      action: 'submitted_for_review',
      fromStatus: 'DRAFT',
      toStatus: 'PENDING_ADMIN_REVIEW',
      details: 'Seller submitted 1 confirmed item for admin review',
      timestamp: serverTimestamp(),
    });
    batchSubmit.set(doc(dbA, 'notifications/notifSparkReview'), {
      notificationId: 'notifSparkReview',
      recipientUid: null,
      recipientRole: 'admin',
      shopId: 'shopA',
      title: 'AI Import Ready for Review',
      body: '1 product submitted from Shop A',
      type: 'approval',
      relatedId: 'jobSpark',
      isRead: false,
      createdAt: serverTimestamp(),
    });
    await assertSucceeds(batchSubmit.commit());

    // Negative: Seller cannot transition job to APPROVED or PUBLISHED or alter approvedCount
    await assertFails(
      updateDoc(doc(dbA, 'product_import_jobs/jobSpark'), {
        status: 'PUBLISHED',
        approvedCount: 1,
        updatedAt: serverTimestamp(),
      }),
    );

    // 3. Admin approves and publishes item + updates job + writes admin audit log
    const batchAdmin = writeBatch(dbAdmin);
    batchAdmin.set(doc(dbAdmin, 'products/prodSpark1'), {
      productId: 'prodSpark1',
      shopId: 'shopA',
      name: 'Sharbati Atta',
      nameHi: 'शरबती आटा',
      brand: 'Aashirvaad',
      categoryId: 'cat-1',
      price: 250,
      mrp: 280,
      discountPercent: 11,
      quantity: 5,
      unit: 'kg',
      availableStockCount: 25,
      stockStatus: 'in_stock',
      imageUrl: 'https://example.com/clean.webp',
      originalImageUrl: 'https://example.com/orig.jpg',
      enhancedImageUrl: 'https://example.com/clean.webp',
      aiSourceJobId: 'jobSpark',
      aiSourceItemId: 'itemSpark1',
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      approvalStatus: 'approved',
      approvalNote: 'Verified',
      isFeatured: false,
      orderCount: 0,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    batchAdmin.update(
      doc(dbAdmin, 'product_import_jobs/jobSpark/items/itemSpark1'),
      {
        status: 'PUBLISHED',
        adminApproved: true,
        adminNote: 'Verified',
        publishedProductId: 'prodSpark1',
        approvedAt: serverTimestamp(),
        publishedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      },
    );
    batchAdmin.update(doc(dbAdmin, 'product_import_jobs/jobSpark'), {
      status: 'PUBLISHED',
      confirmedCount: 0,
      approvedCount: 1,
      publishedCount: 1,
      adminReviewNote: 'All items published',
      reviewedAt: serverTimestamp(),
      publishedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    batchAdmin.set(doc(dbAdmin, 'product_audit_logs/logSparkPublish'), {
      logId: 'logSparkPublish',
      jobId: 'jobSpark',
      itemId: 'itemSpark1',
      productId: 'prodSpark1',
      shopId: 'shopA',
      actorUid: 'admin-uid',
      actorRole: 'admin',
      action: 'admin_approve_and_publish',
      fromStatus: 'PENDING_ADMIN_REVIEW',
      toStatus: 'PUBLISHED',
      details: 'Approved and published prodSpark1',
      timestamp: serverTimestamp(),
    });
    await assertSucceeds(batchAdmin.commit());

    // Negative: Admin cannot publish item without publishedProductId
    await assertFails(
      updateDoc(doc(dbAdmin, 'product_import_jobs/job1/items/itemPending'), {
        status: 'PUBLISHED',
        adminApproved: true,
        publishedProductId: '',
        updatedAt: serverTimestamp(),
      }),
    );

    // Admin can request corrections on pending item
    await assertSucceeds(
      updateDoc(doc(dbAdmin, 'product_import_jobs/job1/items/itemPending'), {
        status: 'NEEDS_CORRECTION',
        adminApproved: false,
        sellerConfirmed: false,
        adminNote: 'Please verify MRP',
        updatedAt: serverTimestamp(),
      }),
    );
  });
});
