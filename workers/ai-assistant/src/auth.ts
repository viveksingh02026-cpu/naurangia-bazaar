import type { CallerProfile, CategoryRef, VerifiedFirebaseToken } from './types.ts';

const GOOGLE_JWK_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const SUPER_ADMIN_EMAIL = 'viveksingh02026@gmail.com';

export class AuthError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

interface GoogleJwk extends JsonWebKey {
  kid?: string;
  alg?: string;
  use?: string;
}

interface JwkCacheState {
  keys: Map<string, GoogleJwk>;
  expiresAtMs: number;
}

let cachedJwks: JwkCacheState | null = null;

export function base64UrlToUint8Array(input: string): Uint8Array {
  const normalized = input.replace(/-/g, '+').replace(/_/g, '/');
  const padding = normalized.length % 4 === 0 ? '' : '='.repeat(4 - (normalized.length % 4));
  const binary = atob(normalized + padding);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

export function decodeJwtPart<T = Record<string, unknown>>(part: string): T {
  const bytes = base64UrlToUint8Array(part);
  const json = new TextDecoder().decode(bytes);
  return JSON.parse(json) as T;
}

function parseMaxAgeMs(cacheControlHeader: string | null): number {
  if (!cacheControlHeader) return 3600 * 1000;
  const match = cacheControlHeader.match(/max-age=(\d+)/i);
  if (!match) return 3600 * 1000;
  const seconds = Number.parseInt(match[1] ?? '3600', 10);
  if (!Number.isFinite(seconds) || seconds <= 0) return 300 * 1000;
  return Math.min(seconds, 24 * 3600) * 1000;
}

async function fetchGoogleJwks(
  fetchImpl: typeof fetch,
  forceRefresh = false,
): Promise<Map<string, GoogleJwk>> {
  const now = Date.now();
  if (!forceRefresh && cachedJwks && cachedJwks.expiresAtMs > now) {
    return cachedJwks.keys;
  }

  const res = await fetchImpl(GOOGLE_JWK_URL, {
    method: 'GET',
    headers: { Accept: 'application/json' },
  });
  if (!res.ok) {
    throw new AuthError(
      503,
      'jwks-unavailable',
      `Failed to fetch Firebase auth public JWKs (HTTP ${res.status}).`,
    );
  }

  const body = (await res.json()) as { keys?: GoogleJwk[] };
  const keys = new Map<string, GoogleJwk>();
  for (const key of body.keys ?? []) {
    if (key.kid && key.kty === 'RSA') {
      keys.set(key.kid, key);
    }
  }
  if (keys.size === 0) {
    throw new AuthError(503, 'jwks-empty', 'Firebase auth JWK set returned zero keys.');
  }

  cachedJwks = {
    keys,
    expiresAtMs: now + parseMaxAgeMs(res.headers.get('cache-control')),
  };
  return keys;
}

export function clearJwkCacheForTests(): void {
  cachedJwks = null;
}

export async function verifyFirebaseIdToken(
  rawToken: string,
  projectId: string,
  options?: {
    fetchImpl?: typeof fetch;
    nowSeconds?: number;
    jwksByKid?: Map<string, JsonWebKey>;
  },
): Promise<VerifiedFirebaseToken> {
  const token = rawToken.trim();
  if (!token) {
    throw new AuthError(401, 'unauthenticated', 'Missing Firebase ID token.');
  }

  const segments = token.split('.');
  if (segments.length !== 3) {
    throw new AuthError(401, 'invalid-token', 'Malformed JWT format.');
  }

  const [headerPart, payloadPart, signaturePart] = segments as [string, string, string];
  let header: { alg?: unknown; kid?: unknown };
  let claims: Record<string, unknown>;
  try {
    header = decodeJwtPart<{ alg?: unknown; kid?: unknown }>(headerPart);
    claims = decodeJwtPart<Record<string, unknown>>(payloadPart);
  } catch {
    throw new AuthError(401, 'invalid-token', 'Unable to decode JWT header or payload.');
  }

  if (header.alg !== 'RS256' || typeof header.kid !== 'string' || !header.kid) {
    throw new AuthError(401, 'invalid-token', 'Unsupported token algorithm or missing kid.');
  }

  const nowSec = options?.nowSeconds ?? Math.floor(Date.now() / 1000);
  const expectedIssuer = `https://securetoken.google.com/${projectId}`;

  if (claims.aud !== projectId) {
    throw new AuthError(401, 'invalid-audience', 'Token audience does not match project.');
  }
  if (claims.iss !== expectedIssuer) {
    throw new AuthError(401, 'invalid-issuer', 'Token issuer is invalid.');
  }
  if (typeof claims.sub !== 'string' || claims.sub.trim().length === 0 || claims.sub.length > 128) {
    throw new AuthError(401, 'invalid-subject', 'Token subject (uid) is invalid.');
  }
  const exp = Number(claims.exp ?? 0);
  const iat = Number(claims.iat ?? 0);
  const authTime = Number(claims.auth_time ?? 0);
  if (!Number.isFinite(exp) || exp <= nowSec) {
    throw new AuthError(401, 'token-expired', 'Firebase ID token has expired.');
  }
  if (!Number.isFinite(iat) || iat > nowSec + 60) {
    throw new AuthError(401, 'invalid-iat', 'Token issued-at timestamp is invalid.');
  }
  if (authTime > nowSec + 60) {
    throw new AuthError(401, 'invalid-auth-time', 'Token auth_time is in the future.');
  }

  let jwk: JsonWebKey | undefined = options?.jwksByKid?.get(header.kid);
  if (!jwk) {
    const fetchImpl = options?.fetchImpl ?? fetch;
    let keys = await fetchGoogleJwks(fetchImpl, false);
    jwk = keys.get(header.kid);
    if (!jwk) {
      keys = await fetchGoogleJwks(fetchImpl, true);
      jwk = keys.get(header.kid);
    }
  }

  if (!jwk) {
    throw new AuthError(401, 'unknown-kid', 'Signing key not found for Firebase token.');
  }

  const cryptoKey = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );

  const signingInput = new TextEncoder().encode(`${headerPart}.${payloadPart}`);
  const signatureBytes = base64UrlToUint8Array(signaturePart);
  const validSig = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    signatureBytes,
    signingInput,
  );
  if (!validSig) {
    throw new AuthError(401, 'invalid-signature', 'Firebase ID token signature check failed.');
  }

  return {
    uid: claims.sub.trim(),
    email: typeof claims.email === 'string' ? claims.email.trim().toLowerCase() : '',
    emailVerified: claims.email_verified === true,
    claims,
  };
}

export function extractBearerToken(authHeader: string | null): string | null {
  if (!authHeader) return null;
  const match = authHeader.trim().match(/^Bearer\s+(.+)$/i);
  return match?.[1]?.trim() || null;
}

type FirestoreFieldValue = {
  stringValue?: string;
  booleanValue?: boolean;
  integerValue?: string;
  doubleValue?: number;
  nullValue?: null;
  mapValue?: { fields?: Record<string, FirestoreFieldValue> };
  arrayValue?: { values?: FirestoreFieldValue[] };
};

export function parseFirestoreValue(val: FirestoreFieldValue | undefined): unknown {
  if (!val) return undefined;
  if ('stringValue' in val) return val.stringValue ?? '';
  if ('booleanValue' in val) return val.booleanValue === true;
  if ('integerValue' in val) return Number.parseInt(val.integerValue ?? '0', 10);
  if ('doubleValue' in val) return Number(val.doubleValue ?? 0);
  if ('nullValue' in val) return null;
  if ('mapValue' in val) {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(val.mapValue?.fields ?? {})) {
      out[k] = parseFirestoreValue(v);
    }
    return out;
  }
  if ('arrayValue' in val) {
    return (val.arrayValue?.values ?? []).map((item) => parseFirestoreValue(item));
  }
  return undefined;
}

export function parseFirestoreDocFields(
  docJson: { fields?: Record<string, FirestoreFieldValue> } | null | undefined,
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(docJson?.fields ?? {})) {
    out[k] = parseFirestoreValue(v);
  }
  return out;
}

async function fetchFirestoreDoc(
  projectId: string,
  docPath: string,
  idToken: string,
  fetchImpl: typeof fetch,
): Promise<Record<string, unknown> | null> {
  const url = `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/databases/(default)/documents/${docPath}`;
  const res = await fetchImpl(url, {
    method: 'GET',
    headers: {
      Authorization: `Bearer ${idToken}`,
      Accept: 'application/json',
    },
  });
  if (res.status === 404) return null;
  if (!res.ok) {
    return null;
  }
  const body = (await res.json()) as { fields?: Record<string, FirestoreFieldValue> };
  return parseFirestoreDocFields(body);
}

export async function verifyCallerAuthorization(params: {
  token: VerifiedFirebaseToken;
  rawIdToken: string;
  projectId: string;
  requestedShopId?: string;
  fetchImpl?: typeof fetch;
}): Promise<CallerProfile> {
  const fetchImpl = params.fetchImpl ?? fetch;
  const isBootstrapSuperAdmin =
    params.token.email === SUPER_ADMIN_EMAIL && params.token.emailVerified;

  const [userDoc, aiConfigDoc, uiControlsDoc] = await Promise.all([
    fetchFirestoreDoc(params.projectId, `users/${params.token.uid}`, params.rawIdToken, fetchImpl),
    fetchFirestoreDoc(params.projectId, 'settings/ai_config', params.rawIdToken, fetchImpl),
    fetchFirestoreDoc(params.projectId, 'settings/ui_controls', params.rawIdToken, fetchImpl),
  ]);

  const aiConfigEnabled = aiConfigDoc ? aiConfigDoc.enabled !== false : true;
  const sellerControls =
    uiControlsDoc && typeof uiControlsDoc.seller === 'object' && uiControlsDoc.seller !== null
      ? (uiControlsDoc.seller as Record<string, unknown>)
      : {};
  const showAiAssist = sellerControls.showAiAssist !== false;

  if (isBootstrapSuperAdmin) {
    return {
      uid: params.token.uid,
      role: 'super_admin',
      shopId: params.requestedShopId?.trim() || '',
      shopName: 'Naurangia Bazaar',
      isAuthorized: true,
      aiEnabled: true,
    };
  }

  if (!userDoc) {
    throw new AuthError(403, 'permission-denied', 'User profile not found.');
  }

  const role = String(userDoc.role ?? '').trim();
  const isActive = userDoc.isActive === true;
  const verificationStatus = String(userDoc.verificationStatus ?? '').trim();
  const userShopId = typeof userDoc.shopId === 'string' ? userDoc.shopId.trim() : '';

  if (
    isActive &&
    (role === 'super_admin' || role === 'sub_admin' || role === 'admin' || role === 'area_manager') &&
    String(userDoc.adminStatus ?? 'active') !== 'suspended'
  ) {
    return {
      uid: params.token.uid,
      role,
      shopId: params.requestedShopId?.trim() || userShopId,
      shopName: 'Naurangia Bazaar',
      isAuthorized: true,
      aiEnabled: true,
    };
  }

  if (
    role !== 'seller' ||
    !isActive ||
    verificationStatus !== 'approved' ||
    !userShopId
  ) {
    throw new AuthError(
      403,
      'permission-denied',
      'Only active, approved sellers assigned to a shop may use the AI Product Assistant.',
    );
  }

  if (params.requestedShopId && params.requestedShopId.trim() !== userShopId) {
    throw new AuthError(
      403,
      'permission-denied',
      'Seller cannot run AI imports for another shop.',
    );
  }

  if (!aiConfigEnabled || !showAiAssist) {
    throw new AuthError(
      403,
      'ai-disabled',
      'AI Product Assistant is currently disabled by Admin.',
    );
  }

  const shopDoc = await fetchFirestoreDoc(
    params.projectId,
    `shops/${userShopId}`,
    params.rawIdToken,
    fetchImpl,
  );
  if (
    shopDoc &&
    (shopDoc.isApproved !== true ||
      shopDoc.isActive !== true ||
      String(shopDoc.sellerUid ?? '') !== params.token.uid)
  ) {
    throw new AuthError(
      403,
      'permission-denied',
      'Seller does not own an active, approved shop.',
    );
  }

  return {
    uid: params.token.uid,
    role: 'seller',
    shopId: userShopId,
    shopName: String(shopDoc?.name ?? userShopId),
    isAuthorized: true,
    aiEnabled: true,
  };
}

export async function fetchActiveCategoriesFromFirestore(
  rawIdToken: string,
  projectId: string,
  fetchImpl: typeof fetch = fetch,
): Promise<CategoryRef[]> {
  try {
    const url = `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/databases/(default)/documents/categories?pageSize=100`;
    const res = await fetchImpl(url, {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${rawIdToken}`,
        Accept: 'application/json',
      },
    });
    if (!res.ok) return [];
    const data = (await res.json()) as {
      documents?: Array<{ name?: string; fields?: Record<string, FirestoreFieldValue> }>;
    };
    const out: CategoryRef[] = [];
    for (const doc of data.documents ?? []) {
      const fields = parseFirestoreDocFields(doc);
      if (fields.isActive === false) continue;
      const docId = (doc.name ?? '').split('/').pop() ?? '';
      const categoryId = String(fields.categoryId ?? docId).trim();
      const nameEn = String(fields.nameEn ?? '').trim();
      const nameHi = String(fields.nameHi ?? '').trim();
      if (categoryId && nameEn) {
        out.push({ categoryId, nameEn, nameHi });
      }
    }
    return out;
  } catch {
    return [];
  }
}
