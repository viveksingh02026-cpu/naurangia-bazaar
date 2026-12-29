import {
  AuthError,
  extractBearerToken,
  fetchActiveCategoriesFromFirestore,
  verifyCallerAuthorization,
  verifyFirebaseIdToken,
} from './auth.ts';
import {
  runGeminiBulkExtract,
  runGeminiSellerChat,
} from './gemini.ts';
import type { GeminiInlinePart } from './gemini.ts';
import {
  bytesToBase64,
  decodeBase64ToBytes,
  detectMimeType,
  extractZipEntries,
  parseCsvText,
  parseXlsxBytes,
  stripDataUriPrefix,
} from './parsers.ts';
import type {
  CategoryRef,
  ChatRequestBody,
  Env,
  ExtractRequestBody,
  IncomingFilePayload,
} from './types.ts';

const DEFAULT_PROJECT_ID = 'naurangia-bazaar-new';
const DEFAULT_GEMINI_MODEL = 'gemini-3.5-flash-lite';
const DEFAULT_MAX_PAYLOAD_BYTES = 8 * 1024 * 1024;
const MAX_CHAT_IMAGES = 6;
const MAX_EXTRACT_FILES = 25;

function buildCorsHeaders(env: Env, requestOrigin?: string | null): Record<string, string> {
  const configured = (env.ALLOWED_ORIGIN ?? '*').trim() || '*';
  const allowOrigin =
    configured === '*' ? '*' : requestOrigin && configured.split(',').map((s) => s.trim()).includes(requestOrigin) ? requestOrigin : configured.split(',')[0]!.trim();

  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Authorization, Content-Type, Accept',
    'Access-Control-Max-Age': '86400',
    Vary: 'Origin',
  };
}

function jsonResponse(
  status: number,
  body: Record<string, unknown>,
  corsHeaders: Record<string, string>,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      ...corsHeaders,
    },
  });
}

function normalizeCategories(input: unknown): CategoryRef[] {
  if (!Array.isArray(input)) return [];
  const out: CategoryRef[] = [];
  for (const item of input) {
    if (!item || typeof item !== 'object') continue;
    const obj = item as Record<string, unknown>;
    const categoryId = String(obj.categoryId ?? '').trim();
    const nameEn = String(obj.nameEn ?? '').trim();
    const nameHi = String(obj.nameHi ?? '').trim();
    if (categoryId && nameEn) {
      out.push({ categoryId, nameEn, nameHi });
    }
  }
  return out;
}

async function resolveCategories(
  clientCategories: CategoryRef[],
  rawIdToken: string,
  projectId: string,
  fetchImpl: typeof fetch,
): Promise<CategoryRef[]> {
  if (clientCategories.length > 0) return clientCategories;
  const live = await fetchActiveCategoriesFromFirestore(rawIdToken, projectId, fetchImpl);
  if (live.length > 0) return live;
  return [
    { categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना' },
    { categoryId: 'cat-fashion', nameEn: 'Fashion & Wear', nameHi: 'फैशन' },
    { categoryId: 'cat-electronics', nameEn: 'Mobiles & Electronics', nameHi: 'इलेक्ट्रॉनिक्स' },
    { categoryId: 'cat-home', nameEn: 'Home & Kitchen', nameHi: 'होम और किचन' },
    { categoryId: 'cat-tools', nameEn: 'Tools & Hardware', nameHi: 'टूल्स और हार्डवेयर' },
  ];
}

function prepareImageParts(files: IncomingFilePayload[], maxCount: number): GeminiInlinePart[] {
  const out: GeminiInlinePart[] = [];
  for (const file of files.slice(0, maxCount)) {
    if (!file?.base64Content) continue;
    const cleanB64 = stripDataUriPrefix(file.base64Content);
    if (!cleanB64) continue;
    const bytes = decodeBase64ToBytes(cleanB64);
    if (bytes.length === 0 || bytes.length > 4 * 1024 * 1024) continue;
    const detected = detectMimeType(file.fileName || 'photo.jpg', bytes, file.claimedMimeType);
    if (detected.kind !== 'image') continue;
    out.push({
      fileName: (file.fileName || `photo.${detected.ext}`).trim().slice(0, 140),
      mimeType: detected.mime,
      base64Data: cleanB64,
    });
  }
  return out;
}

function resolveSourceType(extensions: string[]): string {
  const unique = Array.from(new Set(extensions.filter(Boolean)));
  if (unique.length === 0) return 'chat';
  if (unique.length === 1) {
    const only = unique[0]!;
    if (['xlsx', 'csv', 'pdf', 'txt', 'zip'].includes(only)) return only;
    return 'images';
  }
  if (unique.every((e) => ['jpg', 'jpeg', 'png', 'webp'].includes(e))) {
    return 'images';
  }
  return 'mixed';
}

async function parseBulkFilesForGemini(files: IncomingFilePayload[]): Promise<{
  textBlocks: string[];
  attachments: GeminiInlinePart[];
  warnings: string[];
  sourceType: string;
}> {
  const textBlocks: string[] = [];
  const attachments: GeminiInlinePart[] = [];
  const warnings: string[] = [];
  const extensions: string[] = [];

  for (const file of files.slice(0, MAX_EXTRACT_FILES)) {
    if (!file?.base64Content) {
      warnings.push(`Skipped empty file "${file?.fileName ?? 'unknown'}".`);
      continue;
    }
    const bytes = decodeBase64ToBytes(file.base64Content);
    if (bytes.length === 0) {
      warnings.push(`Skipped empty file "${file.fileName}".`);
      continue;
    }
    const detected = detectMimeType(file.fileName || 'file', bytes, file.claimedMimeType);
    extensions.push(detected.ext);

    if (detected.kind === 'image') {
      attachments.push({
        fileName: file.fileName,
        mimeType: detected.mime,
        base64Data: stripDataUriPrefix(file.base64Content),
      });
    } else if (detected.kind === 'pdf') {
      attachments.push({
        fileName: file.fileName,
        mimeType: 'application/pdf',
        base64Data: stripDataUriPrefix(file.base64Content),
      });
    } else if (detected.kind === 'xlsx') {
      try {
        const text = await parseXlsxBytes(bytes);
        if (text) textBlocks.push(`[File: ${file.fileName}]\n${text}`);
      } catch (err) {
        warnings.push(`Could not parse Excel "${file.fileName}": ${(err as Error).message}`);
      }
    } else if (detected.kind === 'zip') {
      try {
        const entries = await extractZipEntries(bytes);
        for (const entry of entries) {
          const inner = detectMimeType(entry.name, entry.bytes);
          if (inner.kind === 'image') {
            attachments.push({
              fileName: entry.name.split('/').pop() || entry.name,
              mimeType: inner.mime,
              base64Data: bytesToBase64(entry.bytes),
            });
          } else if (inner.kind === 'pdf') {
            attachments.push({
              fileName: entry.name,
              mimeType: 'application/pdf',
              base64Data: bytesToBase64(entry.bytes),
            });
          } else if (inner.kind === 'xlsx') {
            const xlsxText = await parseXlsxBytes(entry.bytes);
            if (xlsxText) textBlocks.push(`[ZIP/${entry.name}]\n${xlsxText}`);
          } else if (inner.kind === 'text') {
            const txt = parseCsvText(new TextDecoder().decode(entry.bytes));
            if (txt) textBlocks.push(`[ZIP/${entry.name}]\n${txt}`);
          }
        }
      } catch (err) {
        warnings.push(`Could not unpack ZIP "${file.fileName}": ${(err as Error).message}`);
      }
    } else if (detected.kind === 'text') {
      const text = parseCsvText(new TextDecoder().decode(bytes));
      if (text) textBlocks.push(`[File: ${file.fileName}]\n${text}`);
    } else {
      warnings.push(`Unsupported file type for "${file.fileName}".`);
    }
  }

  return {
    textBlocks,
    attachments,
    warnings,
    sourceType: resolveSourceType(extensions),
  };
}

export async function handleWorkerRequest(
  request: Request,
  env: Env,
  options?: {
    fetchImpl?: typeof fetch;
    verifyTokenFn?: typeof verifyFirebaseIdToken;
    verifyCallerFn?: typeof verifyCallerAuthorization;
  },
): Promise<Response> {
  const fetchImpl = options?.fetchImpl ?? fetch;
  const corsHeaders = buildCorsHeaders(env, request.headers.get('origin'));
  const url = new URL(request.url);
  const path = url.pathname.replace(/\/+$/, '') || '/';

  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  const projectId = (env.FIREBASE_PROJECT_ID ?? DEFAULT_PROJECT_ID).trim() || DEFAULT_PROJECT_ID;
  const model = (env.GEMINI_MODEL ?? DEFAULT_GEMINI_MODEL).trim() || DEFAULT_GEMINI_MODEL;
  const maxBytes = Number.parseInt(env.MAX_PAYLOAD_BYTES ?? '', 10) || DEFAULT_MAX_PAYLOAD_BYTES;

  if (request.method === 'GET' && (path === '/' || path === '/health')) {
    return jsonResponse(
      200,
      {
        ok: true,
        service: 'naurangia-bazaar-ai-assistant',
        projectId,
        model,
        configured: Boolean(env.GEMINI_API_KEY?.trim()),
      },
      corsHeaders,
    );
  }

  if (request.method !== 'POST') {
    return jsonResponse(405, { ok: false, code: 'method-not-allowed', error: 'Use POST.' }, corsHeaders);
  }

  if (!env.GEMINI_API_KEY || !env.GEMINI_API_KEY.trim()) {
    return jsonResponse(
      503,
      {
        ok: false,
        code: 'ai-not-configured',
        error: 'GEMINI_API_KEY secret is not configured on the Cloudflare Worker.',
      },
      corsHeaders,
    );
  }

  const contentLengthHeader = Number.parseInt(request.headers.get('content-length') ?? '0', 10);
  if (contentLengthHeader > maxBytes) {
    return jsonResponse(
      413,
      {
        ok: false,
        code: 'payload-too-large',
        error: `Request exceeds maximum payload size (${Math.round(maxBytes / (1024 * 1024))} MB).`,
      },
      corsHeaders,
    );
  }

  const rawBody = await request.text();
  if (new TextEncoder().encode(rawBody).length > maxBytes) {
    return jsonResponse(
      413,
      {
        ok: false,
        code: 'payload-too-large',
        error: `Request exceeds maximum payload size (${Math.round(maxBytes / (1024 * 1024))} MB).`,
      },
      corsHeaders,
    );
  }

  const rawIdToken = extractBearerToken(request.headers.get('authorization'));
  if (!rawIdToken) {
    return jsonResponse(
      401,
      { ok: false, code: 'unauthenticated', error: 'Missing Authorization Bearer token.' },
      corsHeaders,
    );
  }

  let bodyJson: Record<string, unknown>;
  try {
    bodyJson = rawBody ? (JSON.parse(rawBody) as Record<string, unknown>) : {};
  } catch {
    return jsonResponse(400, { ok: false, code: 'invalid-json', error: 'Invalid JSON request body.' }, corsHeaders);
  }

  try {
    const verifyTokenFn = options?.verifyTokenFn ?? verifyFirebaseIdToken;
    const verifyCallerFn = options?.verifyCallerFn ?? verifyCallerAuthorization;

    const verifiedToken = await verifyTokenFn(rawIdToken, projectId, { fetchImpl });
    const caller = await verifyCallerFn({
      token: verifiedToken,
      rawIdToken,
      projectId,
      requestedShopId: typeof bodyJson.shopId === 'string' ? bodyJson.shopId : undefined,
      fetchImpl,
    });

    if (path === '/chat' || path === '/sellerAiAssistantChat') {
      const chatBody = bodyJson as ChatRequestBody;
      const message = String(chatBody.message ?? '').trim();
      const images = prepareImageParts(chatBody.images ?? [], MAX_CHAT_IMAGES);
      if (!message && images.length === 0) {
        return jsonResponse(
          400,
          { ok: false, code: 'invalid-argument', error: 'Enter a message or attach a product photo.' },
          corsHeaders,
        );
      }

      const categories = await resolveCategories(
        normalizeCategories(chatBody.categories),
        rawIdToken,
        projectId,
        fetchImpl,
      );

      const chatResult = await runGeminiSellerChat({
        apiKey: env.GEMINI_API_KEY.trim(),
        model,
        shopName: String(chatBody.shopName ?? '').trim() || caller.shopName,
        message,
        sellerNotes: chatBody.sellerNotes,
        categories,
        images,
        fetchImpl,
      });

      return jsonResponse(
        200,
        {
          ok: true,
          ...chatResult,
          extractedCount: chatResult.extractedProducts.length,
        },
        corsHeaders,
      );
    }

    if (path === '/extract' || path === '/createAndProcessImportJob') {
      const extractBody = bodyJson as ExtractRequestBody;
      const files = Array.isArray(extractBody.files) ? extractBody.files : [];
      if (files.length === 0 || files.length > MAX_EXTRACT_FILES) {
        return jsonResponse(
          400,
          {
            ok: false,
            code: 'invalid-argument',
            error: `Provide between 1 and ${MAX_EXTRACT_FILES} files.`,
          },
          corsHeaders,
        );
      }

      const parsed = await parseBulkFilesForGemini(files);
      if (parsed.textBlocks.length === 0 && parsed.attachments.length === 0) {
        return jsonResponse(
          400,
          {
            ok: false,
            code: 'invalid-argument',
            error: parsed.warnings[0] || 'No supported text, spreadsheet, PDF, or photo content found.',
          },
          corsHeaders,
        );
      }

      const categories = await resolveCategories(
        normalizeCategories(extractBody.categories),
        rawIdToken,
        projectId,
        fetchImpl,
      );

      const extractResult = await runGeminiBulkExtract({
        apiKey: env.GEMINI_API_KEY.trim(),
        model,
        shopName: String(extractBody.shopName ?? '').trim() || caller.shopName,
        textPayload: parsed.textBlocks.join('\n\n'),
        sellerNotes: extractBody.sellerNotes,
        categories,
        attachments: parsed.attachments,
        fetchImpl,
      });

      return jsonResponse(
        200,
        {
          ok: true,
          sourceType: parsed.sourceType,
          extractedProducts: extractResult.extractedProducts,
          warnings: [...parsed.warnings, ...extractResult.warnings],
          tokensUsed: extractResult.tokensUsed,
          model: extractResult.model,
        },
        corsHeaders,
      );
    }

    return jsonResponse(404, { ok: false, code: 'not-found', error: `Unknown route "${path}".` }, corsHeaders);
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse(err.status, { ok: false, code: err.code, error: err.message }, corsHeaders);
    }
    return jsonResponse(
      502,
      {
        ok: false,
        code: 'ai-upstream-error',
        error: (err as Error).message || 'AI processing failed.',
      },
      corsHeaders,
    );
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    return handleWorkerRequest(request, env);
  },
};
