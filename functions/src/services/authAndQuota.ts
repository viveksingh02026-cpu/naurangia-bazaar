import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { BOOTSTRAP_SUPER_ADMIN_EMAIL, getDb } from '../config/firebase.js';
import { AiRuntimeConfig, DEFAULT_AI_CONFIG } from '../types/aiListing.js';

export interface VerifiedActor {
  uid: string;
  role: 'super_admin' | 'admin' | 'seller' | 'customer';
  shopId?: string;
}

export interface AuthTokenContext {
  uid: string;
  token: {
    email?: string;
    email_verified?: boolean;
    [key: string]: unknown;
  };
}

export async function assertVerifiedSeller(
  auth: AuthTokenContext | undefined,
): Promise<{ uid: string; shopId: string; shopName: string }> {
  if (!auth?.uid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }
  const db = getDb();
  const userSnap = await db.collection('users').doc(auth.uid).get();
  if (!userSnap.exists) {
    throw new HttpsError('permission-denied', 'User profile not found.');
  }
  const user = userSnap.data() ?? {};
  const role = String(user.role ?? '');
  const isActive = user.isActive === true;
  const verificationStatus = String(user.verificationStatus ?? '');
  const shopId = typeof user.shopId === 'string' ? user.shopId.trim() : '';

  if (
    role !== 'seller' ||
    !isActive ||
    verificationStatus !== 'approved' ||
    !shopId
  ) {
    throw new HttpsError(
      'permission-denied',
      'Only active, approved sellers assigned to a shop may use the AI Product Assistant.',
    );
  }

  const shopSnap = await db.collection('shops').doc(shopId).get();
  if (!shopSnap.exists) {
    throw new HttpsError('permission-denied', 'Assigned shop not found.');
  }
  const shop = shopSnap.data() ?? {};
  if (
    shop.isApproved !== true ||
    shop.isActive !== true ||
    String(shop.sellerUid ?? '') !== auth.uid
  ) {
    throw new HttpsError(
      'permission-denied',
      'Seller does not own an active approved shop.',
    );
  }

  return {
    uid: auth.uid,
    shopId,
    shopName: String(shop.name ?? shopId),
  };
}

export async function assertAuthorizedAdmin(
  auth: AuthTokenContext | undefined,
): Promise<{ uid: string; role: 'super_admin' | 'admin' }> {
  if (!auth?.uid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const email = String(auth.token?.email ?? '').toLowerCase();
  const emailVerified = auth.token?.email_verified === true;
  if (email === BOOTSTRAP_SUPER_ADMIN_EMAIL && emailVerified) {
    return { uid: auth.uid, role: 'super_admin' };
  }

  const db = getDb();
  const userSnap = await db.collection('users').doc(auth.uid).get();
  if (!userSnap.exists) {
    throw new HttpsError('permission-denied', 'Admin profile not found.');
  }
  const user = userSnap.data() ?? {};
  const role = String(user.role ?? '');
  if (user.isActive !== true || (role !== 'admin' && role !== 'super_admin')) {
    throw new HttpsError(
      'permission-denied',
      'Only authorized Admin accounts may perform this action.',
    );
  }

  return {
    uid: auth.uid,
    role: role === 'super_admin' ? 'super_admin' : 'admin',
  };
}

export async function loadAiRuntimeConfig(): Promise<AiRuntimeConfig> {
  const db = getDb();
  const snap = await db.collection('settings').doc('ai_config').get();
  if (!snap.exists) {
    return { ...DEFAULT_AI_CONFIG };
  }
  const data = snap.data() ?? {};
  return {
    enabled:
      typeof data.enabled === 'boolean' ? data.enabled : DEFAULT_AI_CONFIG.enabled,
    monthlyBudgetUsd:
      typeof data.monthlyBudgetUsd === 'number'
        ? data.monthlyBudgetUsd
        : DEFAULT_AI_CONFIG.monthlyBudgetUsd,
    maxSellerDailyJobs:
      typeof data.maxSellerDailyJobs === 'number'
        ? data.maxSellerDailyJobs
        : DEFAULT_AI_CONFIG.maxSellerDailyJobs,
    maxSellerDailyAiItems:
      typeof data.maxSellerDailyAiItems === 'number'
        ? data.maxSellerDailyAiItems
        : DEFAULT_AI_CONFIG.maxSellerDailyAiItems,
    maxSellerDailyEnhancements:
      typeof data.maxSellerDailyEnhancements === 'number'
        ? data.maxSellerDailyEnhancements
        : DEFAULT_AI_CONFIG.maxSellerDailyEnhancements,
    enableNanoBananaEnhance:
      typeof data.enableNanoBananaEnhance === 'boolean'
        ? data.enableNanoBananaEnhance
        : DEFAULT_AI_CONFIG.enableNanoBananaEnhance,
    textModel:
      typeof data.textModel === 'string' && data.textModel.trim()
        ? data.textModel.trim()
        : DEFAULT_AI_CONFIG.textModel,
    imageModel:
      typeof data.imageModel === 'string' && data.imageModel.trim()
        ? data.imageModel.trim()
        : DEFAULT_AI_CONFIG.imageModel,
  };
}

export function getIstDateKeys(now: Date = new Date()): {
  dayKey: string;
  monthKey: string;
} {
  // India Standard Time (UTC+5:30)
  const istMs = now.getTime() + 330 * 60 * 1000;
  const istDate = new Date(istMs);
  const year = istDate.getUTCFullYear();
  const month = String(istDate.getUTCMonth() + 1).padStart(2, '0');
  const day = String(istDate.getUTCDate()).padStart(2, '0');
  return {
    dayKey: `${year}-${month}-${day}`,
    monthKey: `${year}-${month}`,
  };
}

export async function enforceAndReserveQuota(params: {
  shopId: string;
  jobsDelta?: number;
  itemsDelta?: number;
  enhancementsDelta?: number;
  estimatedCostUsd?: number;
}): Promise<AiRuntimeConfig> {
  const config = await loadAiRuntimeConfig();
  if (!config.enabled) {
    throw new HttpsError(
      'failed-precondition',
      'AI Product Assistant is currently paused by Market Admin.',
    );
  }

  const db = getDb();
  const { dayKey, monthKey } = getIstDateKeys();
  const quotaRef = db.collection('ai_usage_quotas').doc(params.shopId);
  const monthlyRef = db.collection('ai_monthly_usage').doc(monthKey);

  const jobsDelta = params.jobsDelta ?? 0;
  const itemsDelta = params.itemsDelta ?? 0;
  const enhancementsDelta = params.enhancementsDelta ?? 0;
  const estCost = params.estimatedCostUsd ?? 0;

  await db.runTransaction(async (tx) => {
    const [quotaSnap, monthSnap] = await Promise.all([
      tx.get(quotaRef),
      tx.get(monthlyRef),
    ]);

    const quotaData = quotaSnap.data() ?? {};
    const sameDay = String(quotaData.dayKey ?? '') === dayKey;
    const jobsToday = sameDay ? Number(quotaData.jobsToday ?? 0) : 0;
    const aiItemsToday = sameDay ? Number(quotaData.aiItemsToday ?? 0) : 0;
    const enhancementsToday = sameDay
      ? Number(quotaData.enhancementsToday ?? 0)
      : 0;

    if (jobsToday + jobsDelta > config.maxSellerDailyJobs) {
      throw new HttpsError(
        'resource-exhausted',
        `Daily upload job limit reached (${config.maxSellerDailyJobs}/day). Please try again tomorrow.`,
      );
    }
    if (aiItemsToday + itemsDelta > config.maxSellerDailyAiItems) {
      throw new HttpsError(
        'resource-exhausted',
        `Daily AI product extraction limit reached (${config.maxSellerDailyAiItems}/day).`,
      );
    }
    if (
      enhancementsToday + enhancementsDelta >
      config.maxSellerDailyEnhancements
    ) {
      throw new HttpsError(
        'resource-exhausted',
        `Daily image enhancement quota reached (${config.maxSellerDailyEnhancements}/day).`,
      );
    }

    const monthData = monthSnap.data() ?? {};
    const currentSpend = Number(monthData.totalCostUsd ?? 0);
    if (currentSpend + estCost > config.monthlyBudgetUsd) {
      throw new HttpsError(
        'resource-exhausted',
        `Monthly AI budget cap ($${config.monthlyBudgetUsd.toFixed(2)}) reached. Contact Admin to increase budget.`,
      );
    }

    tx.set(
      quotaRef,
      {
        shopId: params.shopId,
        dayKey,
        jobsToday: jobsToday + jobsDelta,
        aiItemsToday: aiItemsToday + itemsDelta,
        enhancementsToday: enhancementsToday + enhancementsDelta,
        totalJobsAllTime:
          Number(quotaData.totalJobsAllTime ?? 0) + jobsDelta,
        totalItemsAllTime:
          Number(quotaData.totalItemsAllTime ?? 0) + itemsDelta,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );

    if (estCost > 0 || jobsDelta > 0) {
      tx.set(
        monthlyRef,
        {
          monthKey,
          totalJobs: Number(monthData.totalJobs ?? 0) + jobsDelta,
          totalCostUsd: currentSpend,
          reservedCostUsd: Number(monthData.reservedCostUsd ?? 0) + estCost,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    }
  });

  return config;
}

export async function recordAiSpendActual(params: {
  shopId: string;
  model: string;
  tokensUsed: number;
  actualCostUsd: number;
  itemsProcessed?: number;
  enhancementsDone?: number;
}): Promise<void> {
  const db = getDb();
  const { dayKey, monthKey } = getIstDateKeys();
  const quotaRef = db.collection('ai_usage_quotas').doc(params.shopId);
  const monthlyRef = db.collection('ai_monthly_usage').doc(monthKey);

  await db.runTransaction(async (tx) => {
    const [qSnap, mSnap] = await Promise.all([
      tx.get(quotaRef),
      tx.get(monthlyRef),
    ]);
    const q = qSnap.data() ?? {};
    const m = mSnap.data() ?? {};
    const sameDay = String(q.dayKey ?? '') === dayKey;

    tx.set(
      quotaRef,
      {
        shopId: params.shopId,
        dayKey,
        aiItemsToday:
          (sameDay ? Number(q.aiItemsToday ?? 0) : 0) +
          (params.itemsProcessed ?? 0),
        enhancementsToday:
          (sameDay ? Number(q.enhancementsToday ?? 0) : 0) +
          (params.enhancementsDone ?? 0),
        tokensUsedAllTime:
          Number(q.tokensUsedAllTime ?? 0) + params.tokensUsed,
        estimatedCostUsdAllTime:
          Number(q.estimatedCostUsdAllTime ?? 0) + params.actualCostUsd,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );

    tx.set(
      monthlyRef,
      {
        monthKey,
        totalTokens: Number(m.totalTokens ?? 0) + params.tokensUsed,
        totalCostUsd: Number(m.totalCostUsd ?? 0) + params.actualCostUsd,
        totalEnhancements:
          Number(m.totalEnhancements ?? 0) + (params.enhancementsDone ?? 0),
        lastModelUsed: params.model,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  });
}

export async function writeProductAuditLog(params: {
  jobId: string;
  itemId?: string;
  productId?: string;
  shopId: string;
  actorUid: string;
  actorRole: 'seller' | 'admin' | 'system' | 'ai';
  action: string;
  fromStatus: string;
  toStatus: string;
  details: string;
  model?: string;
  tokensUsed?: number;
  estimatedCostUsd?: number;
}): Promise<string> {
  const db = getDb();
  const ref = db.collection('product_audit_logs').doc();
  const payload: Record<string, unknown> = {
    logId: ref.id,
    jobId: params.jobId,
    shopId: params.shopId,
    actorUid: params.actorUid,
    actorRole: params.actorRole,
    action: params.action,
    fromStatus: params.fromStatus,
    toStatus: params.toStatus,
    details: params.details.slice(0, 500),
    timestamp: FieldValue.serverTimestamp(),
  };
  if (params.itemId) payload.itemId = params.itemId;
  if (params.productId) payload.productId = params.productId;
  if (params.model) payload.model = params.model;
  if (typeof params.tokensUsed === 'number') payload.tokensUsed = params.tokensUsed;
  if (typeof params.estimatedCostUsd === 'number') {
    payload.estimatedCostUsd = params.estimatedCostUsd;
  }
  await ref.set(payload);
  return ref.id;
}

export function estimateGeminiCostUsd(
  model: string,
  totalTokens: number,
  generatedImageCount = 0,
): number {
  const perMillionRate = model.includes('flash-lite')
    ? 0.2
    : model.includes('helium')
      ? 0.5
      : 1.5;
  const textCost = (Math.max(0, totalTokens) / 1_000_000) * perMillionRate;
  const imageCost = Math.max(0, generatedImageCount) * 0.04;
  return Number((textCost + imageCost).toFixed(6));
}
