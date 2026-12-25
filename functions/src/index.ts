import crypto from 'node:crypto';
import { FieldValue } from 'firebase-admin/firestore';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  DEFAULT_STORAGE_BUCKET,
  ENFORCE_APP_CHECK,
  getDb,
  getFirebaseAuth,
  getFirebaseStorage,
  NAMED_DATABASE_ID,
  REGION,
} from './config/firebase.js';
import {
  assertAuthorizedAdmin,
  assertVerifiedSeller,
  enforceAndReserveQuota,
  loadAiRuntimeConfig,
  recordAiSpendActual,
  writeProductAuditLog,
} from './services/authAndQuota.js';
import { GEMINI_API_KEY_SECRET } from './services/geminiClient.js';
import {
  loadActiveCategories,
  runSellerAiChat,
} from './services/geminiExtractor.js';
import { enhanceProductImage } from './services/imageEnhancer.js';
import {
  adminModerateAndPublishItems,
  buildStorageDownloadUrl,
  confirmAndSubmitJobForReview,
  IncomingFilePayload,
  processImportJob,
} from './services/importWorkflow.js';

const callableOptions = {
  region: REGION,
  secrets: [GEMINI_API_KEY_SECRET],
  enforceAppCheck: ENFORCE_APP_CHECK,
  memory: '1GiB' as const,
  timeoutSeconds: 300,
};

async function syncUserCustomClaimsForUid(
  uid: string,
  previousRole?: string,
): Promise<void> {
  if (!uid) return;
  const db = getDb();
  const auth = getFirebaseAuth();
  const userSnap = await db.collection('users').doc(uid).get();

  if (!userSnap.exists) {
    await auth
      .setCustomUserClaims(uid, {
        role: 'customer',
        shopId: '',
        active: false,
        sellerApproved: false,
      })
      .catch(() => undefined);
    await auth.revokeRefreshTokens(uid).catch(() => undefined);
    return;
  }

  const u = userSnap.data() ?? {};
  const role = String(u.role ?? 'customer');
  const active = u.isActive === true;
  const verificationStatus = String(u.verificationStatus ?? '');
  const shopId = typeof u.shopId === 'string' ? u.shopId : '';

  let sellerApproved = false;
  if (role === 'seller' && active && verificationStatus === 'approved' && shopId) {
    const shopSnap = await db.collection('shops').doc(shopId).get();
    const s = shopSnap.data() ?? {};
    sellerApproved =
      s.isApproved === true &&
      s.isActive === true &&
      String(s.sellerUid ?? '') === uid;
  }

  await auth
    .setCustomUserClaims(uid, {
      role,
      shopId,
      active,
      sellerApproved,
    })
    .catch(() => undefined);

  const downgradedToCustomer =
    Boolean(previousRole) && previousRole !== 'customer' && role === 'customer';
  if (!active || (role === 'seller' && !sellerApproved) || downgradedToCustomer) {
    await auth.revokeRefreshTokens(uid).catch(() => undefined);
  }
}

export const syncUserClaimsOnProfileWrite = onDocumentWritten(
  {
    database: NAMED_DATABASE_ID,
    document: 'users/{uid}',
    region: REGION,
  },
  async (event) => {
    const prevRoleRaw = event.data?.before.data()?.role;
    const prevRole = typeof prevRoleRaw === 'string' ? prevRoleRaw : undefined;
    await syncUserCustomClaimsForUid(event.params.uid, prevRole);
  },
);

export const syncShopClaimsOnShopWrite = onDocumentWritten(
  {
    database: NAMED_DATABASE_ID,
    document: 'shops/{shopId}',
    region: REGION,
  },
  async (event) => {
    const beforeUid = String(event.data?.before.data()?.sellerUid ?? '').trim();
    const afterUid = String(event.data?.after.data()?.sellerUid ?? '').trim();
    const uids = new Set<string>(
      [beforeUid, afterUid].filter((id) => id.length > 0),
    );
    for (const uid of uids) {
      await syncUserCustomClaimsForUid(uid);
    }
  },
);

export const syncMyAuthClaims = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError('unauthenticated', 'Authentication required.');
    }
    await syncUserCustomClaimsForUid(request.auth.uid);
    return { ok: true };
  },
);

export const createAndProcessImportJob = onCall(
  callableOptions,
  async (request) => {
    const seller = await assertVerifiedSeller(request.auth);
    const data = (request.data ?? {}) as {
      files?: IncomingFilePayload[];
      sellerNotes?: string;
      enhanceImages?: boolean;
      whiteBackground?: boolean;
      useAiBackgroundRemoval?: boolean;
    };

    const files = Array.isArray(data.files) ? data.files : [];
    return processImportJob({
      sellerUid: seller.uid,
      shopId: seller.shopId,
      shopName: seller.shopName,
      files,
      sellerNotes: data.sellerNotes,
      enhanceImages: Boolean(data.enhanceImages),
      whiteBackground: data.whiteBackground !== false,
      useAiBackgroundRemoval: Boolean(data.useAiBackgroundRemoval),
    });
  },
);

export const retryFailedImportJob = onCall(
  callableOptions,
  async (request) => {
    const seller = await assertVerifiedSeller(request.auth);
    const data = (request.data ?? {}) as {
      jobId?: string;
      enhanceImages?: boolean;
      whiteBackground?: boolean;
      useAiBackgroundRemoval?: boolean;
    };
    const jobId = String(data.jobId ?? '').trim();
    if (!jobId) {
      throw new HttpsError('invalid-argument', 'jobId is required.');
    }

    const db = getDb();
    const jobRef = db.collection('product_import_jobs').doc(jobId);
    const snap = await jobRef.get();
    if (!snap.exists) {
      throw new HttpsError('not-found', 'Import job not found.');
    }
    const job = snap.data() ?? {};
    if (String(job.shopId ?? '') !== seller.shopId) {
      throw new HttpsError('permission-denied', 'Cannot retry another shop job.');
    }
    if (String(job.status ?? '') !== 'FAILED') {
      throw new HttpsError(
        'failed-precondition',
        'Only FAILED jobs can be retried.',
      );
    }

    const retryCount = Number(job.retryCount ?? 0);
    const maxRetries = Number(job.maxRetries ?? 3);
    if (retryCount >= maxRetries) {
      throw new HttpsError(
        'resource-exhausted',
        `Retry limit (${maxRetries}) exceeded for this job.`,
      );
    }

    const manifests = Array.isArray(job.files) ? job.files : [];
    const filesPayload: IncomingFilePayload[] = manifests
      .filter((m) => m && typeof m.storagePath === 'string')
      .map((m) => ({
        fileName: String(m.originalName ?? m.sanitizedName ?? 'file'),
        claimedMimeType: String(m.detectedMimeType ?? ''),
        storagePath: String(m.storagePath),
      }));

    if (filesPayload.length === 0) {
      throw new HttpsError(
        'failed-precondition',
        'Original uploaded files are missing; please start a new upload.',
      );
    }

    // Clear partial draft docs before re-running safely
    const partialItems = await jobRef.collection('items').get();
    if (!partialItems.empty) {
      const batch = db.batch();
      partialItems.docs.forEach((d) => batch.delete(d.ref));
      await batch.commit();
    }

    await writeProductAuditLog({
      jobId,
      shopId: seller.shopId,
      actorUid: seller.uid,
      actorRole: 'seller',
      action: 'job_retried',
      fromStatus: 'FAILED',
      toStatus: 'UPLOADED',
      details: `Seller triggered retry #${retryCount + 1}.`,
    });

    const result = await processImportJob({
      sellerUid: seller.uid,
      shopId: seller.shopId,
      shopName: seller.shopName,
      jobId,
      files: filesPayload,
      sellerNotes: String(job.sellerNotes ?? ''),
      enhanceImages: Boolean(data.enhanceImages),
      whiteBackground: data.whiteBackground !== false,
      useAiBackgroundRemoval: Boolean(data.useAiBackgroundRemoval),
    });

    await jobRef.update({
      retryCount: retryCount + 1,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return result;
  },
);

export const enhanceImportItemImage = onCall(
  callableOptions,
  async (request) => {
    const seller = await assertVerifiedSeller(request.auth);
    const data = (request.data ?? {}) as {
      jobId?: string;
      itemId?: string;
      whiteBackground?: boolean;
      useAiBackgroundRemoval?: boolean;
    };

    const jobId = String(data.jobId ?? '').trim();
    const itemId = String(data.itemId ?? '').trim();
    if (!jobId || !itemId) {
      throw new HttpsError('invalid-argument', 'jobId and itemId are required.');
    }

    const db = getDb();
    const itemRef = db
      .collection('product_import_jobs')
      .doc(jobId)
      .collection('items')
      .doc(itemId);
    const itemSnap = await itemRef.get();
    if (!itemSnap.exists) {
      throw new HttpsError('not-found', 'Draft item not found.');
    }
    const item = itemSnap.data() ?? {};
    if (String(item.shopId ?? '') !== seller.shopId) {
      throw new HttpsError('permission-denied', 'Item belongs to another shop.');
    }

    const originalPaths = Array.isArray(item.originalImagePaths)
      ? (item.originalImagePaths as string[])
      : [];
    if (originalPaths.length === 0) {
      throw new HttpsError(
        'failed-precondition',
        'No original product photo linked to enhance.',
      );
    }

    const config = await enforceAndReserveQuota({
      shopId: seller.shopId,
      enhancementsDelta: 1,
      estimatedCostUsd: data.useAiBackgroundRemoval ? 0.04 : 0,
    });

    const bucket = getFirebaseStorage().bucket(DEFAULT_STORAGE_BUCKET);
    const origPath = originalPaths[0]!;
    const [srcBuffer] = await bucket.file(origPath).download();
    const mimeType = origPath.endsWith('.png')
      ? 'image/png'
      : origPath.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';

    const enhanced = await enhanceProductImage({
      sourceBuffer: srcBuffer,
      sourceMimeType: mimeType,
      useAiBackgroundRemoval:
        Boolean(data.useAiBackgroundRemoval) && config.enableNanoBananaEnhance,
      whiteBackground: data.whiteBackground !== false,
      imageModel: config.imageModel,
    });

    const targetPath = `shops/${seller.shopId}/imports/${jobId}/enhanced-images/${itemId}/${enhanced.sha256.slice(0, 12)}.webp`;
    const token = crypto.randomUUID();
    await bucket.file(targetPath).save(enhanced.webpBuffer, {
      resumable: false,
      contentType: 'image/webp',
      metadata: {
        cacheControl: 'public, max-age=31536000',
        metadata: {
          sellerUid: seller.uid,
          shopId: seller.shopId,
          jobId,
          itemId,
          firebaseStorageDownloadTokens: token,
        },
      },
    });
    const url = buildStorageDownloadUrl(targetPath, token, bucket.name);

    await itemRef.update({
      enhancedImagePath: targetPath,
      enhancedImageUrl: url,
      selectedImageMode: 'enhanced',
      imageEnhancementStatus: 'done',
      imageWidth: enhanced.width,
      imageHeight: enhanced.height,
      imageSizeBytes: enhanced.sizeBytes,
      updatedAt: FieldValue.serverTimestamp(),
    });

    if (enhanced.usedAiBackgroundRemoval) {
      await recordAiSpendActual({
        shopId: seller.shopId,
        model: config.imageModel,
        tokensUsed: 0,
        actualCostUsd: 0.04,
        enhancementsDone: 1,
      });
    }

    await writeProductAuditLog({
      jobId,
      itemId,
      shopId: seller.shopId,
      actorUid: seller.uid,
      actorRole: 'ai',
      action: 'image_enhanced',
      fromStatus: String(item.status ?? 'DRAFT'),
      toStatus: String(item.status ?? 'DRAFT'),
      details: `Generated ${enhanced.width}x${enhanced.height} WebP image (AI bg removal: ${enhanced.usedAiBackgroundRemoval}); original preserved untouched.`,
      model: enhanced.usedAiBackgroundRemoval ? config.imageModel : 'sharp-local',
      estimatedCostUsd: enhanced.usedAiBackgroundRemoval ? 0.04 : 0,
    });

    return {
      enhancedImagePath: targetPath,
      enhancedImageUrl: url,
      width: enhanced.width,
      height: enhanced.height,
      sizeBytes: enhanced.sizeBytes,
      usedAiBackgroundRemoval: enhanced.usedAiBackgroundRemoval,
      warnings: enhanced.warnings,
    };
  },
);

export const sellerAiAssistantChat = onCall(
  callableOptions,
  async (request) => {
    const seller = await assertVerifiedSeller(request.auth);
    const data = (request.data ?? {}) as {
      message?: string;
      createDraftJob?: boolean;
      images?: IncomingFilePayload[];
    };
    const message = String(data.message ?? '').trim();
    if (!message && !(data.images?.length)) {
      throw new HttpsError(
        'invalid-argument',
        'Please enter a message or attach a product photo.',
      );
    }

    const config = await loadAiRuntimeConfig();
    if (!config.enabled) {
      throw new HttpsError(
        'failed-precondition',
        'AI Product Assistant is currently disabled by Admin.',
      );
    }

    // If user wants to create a real draft job directly with photos or chat items
    if (data.createDraftJob && (data.images?.length || message)) {
      const files: IncomingFilePayload[] = [
        ...(data.images ?? []),
        ...(message
          ? [
              {
                fileName: 'assistant_prompt.txt',
                claimedMimeType: 'text/plain',
                base64Content: Buffer.from(message, 'utf8').toString('base64'),
              },
            ]
          : []),
      ];
      const jobRes = await processImportJob({
        sellerUid: seller.uid,
        shopId: seller.shopId,
        shopName: seller.shopName,
        files,
        sellerNotes: message,
      });
      return {
        replyEn: `Extracted ${jobRes.totalItems} draft item(s) into job ${jobRes.jobId}. Please review and confirm before sending to Admin.`,
        replyHi: `आपके ${jobRes.totalItems} उत्पाद ड्राफ्ट तैयार हो गए हैं (जॉब ${jobRes.jobId})। एडमिन को भेजने से पहले कृपया कीमत और विवरण जांच कर पुष्टि करें।`,
        jobId: jobRes.jobId,
        extractedCount: jobRes.totalItems,
      };
    }

    await enforceAndReserveQuota({
      shopId: seller.shopId,
      itemsDelta: 1,
      estimatedCostUsd: 0.002,
    });

    const categories = await loadActiveCategories();
    const { validateUploadedBuffer } = await import('./services/fileProcessor/mimeValidator.js');
    const chatImages: Array<{
      fileName: string;
      mimeType: 'image/jpeg' | 'image/png' | 'image/webp';
      buffer: Buffer;
    }> = [];
    for (const img of (data.images ?? []).slice(0, 4)) {
      if (!img?.base64Content) continue;
      const cleanB64 = img.base64Content.includes(',')
        ? img.base64Content.split(',').pop() ?? ''
        : img.base64Content;
      const buf = Buffer.from(cleanB64, 'base64');
      const v = await validateUploadedBuffer({
        fileName: img.fileName || 'photo.jpg',
        buffer: buf,
        claimedMimeType: img.claimedMimeType,
      });
      if (v.valid && v.kind === 'image') {
        chatImages.push({
          fileName: v.sanitizedName,
          mimeType: v.detectedMimeType as 'image/jpeg' | 'image/png' | 'image/webp',
          buffer: buf,
        });
      }
    }

    const chatRes = await runSellerAiChat({
      message: message || 'Identify products in attached photos.',
      categories,
      shopName: seller.shopName,
      images: chatImages,
      model: config.textModel,
    });

    await recordAiSpendActual({
      shopId: seller.shopId,
      model: config.textModel,
      tokensUsed: chatRes.tokensUsed,
      actualCostUsd: chatRes.estimatedCostUsd,
    });

    return chatRes;
  },
);

export const submitImportJobForReview = onCall(
  callableOptions,
  async (request) => {
    const seller = await assertVerifiedSeller(request.auth);
    const data = (request.data ?? {}) as {
      jobId?: string;
      itemIds?: string[];
    };
    const jobId = String(data.jobId ?? '').trim();
    if (!jobId) {
      throw new HttpsError('invalid-argument', 'jobId is required.');
    }
    return confirmAndSubmitJobForReview({
      jobId,
      sellerUid: seller.uid,
      shopId: seller.shopId,
      itemIds: data.itemIds,
    });
  },
);

export const adminReviewImportItems = onCall(
  callableOptions,
  async (request) => {
    const admin = await assertAuthorizedAdmin(request.auth);
    const data = (request.data ?? {}) as {
      jobId?: string;
      action?: 'approve_and_publish' | 'approve_only' | 'reject' | 'request_corrections';
      itemIds?: string[];
      note?: string;
    };

    const jobId = String(data.jobId ?? '').trim();
    const action = data.action;
    const itemIds = Array.isArray(data.itemIds) ? data.itemIds : [];
    if (!jobId || !action || itemIds.length === 0) {
      throw new HttpsError(
        'invalid-argument',
        'jobId, action, and non-empty itemIds are required.',
      );
    }
    if (
      ![
        'approve_and_publish',
        'approve_only',
        'reject',
        'request_corrections',
      ].includes(action)
    ) {
      throw new HttpsError('invalid-argument', `Unsupported action "${action}".`);
    }

    return adminModerateAndPublishItems({
      jobId,
      adminUid: admin.uid,
      action,
      itemIds,
      note: data.note,
    });
  },
);

export const publishApprovedImportItems = onCall(
  callableOptions,
  async (request) => {
    const admin = await assertAuthorizedAdmin(request.auth);
    const data = (request.data ?? {}) as {
      jobId?: string;
      itemIds?: string[];
    };
    const jobId = String(data.jobId ?? '').trim();
    if (!jobId) {
      throw new HttpsError('invalid-argument', 'jobId is required.');
    }
    const itemIds = Array.isArray(data.itemIds) ? data.itemIds : [];
    if (itemIds.length === 0) {
      const db = getDb();
      const approvedSnap = await db
        .collection('product_import_jobs')
        .doc(jobId)
        .collection('items')
        .where('status', '==', 'APPROVED')
        .get();
      if (approvedSnap.empty) {
        throw new HttpsError(
          'failed-precondition',
          'No APPROVED items awaiting publishing in this job.',
        );
      }
      return adminModerateAndPublishItems({
        jobId,
        adminUid: admin.uid,
        action: 'approve_and_publish',
        itemIds: approvedSnap.docs.map((d) => d.id),
      });
    }

    return adminModerateAndPublishItems({
      jobId,
      adminUid: admin.uid,
      action: 'approve_and_publish',
      itemIds,
    });
  },
);
