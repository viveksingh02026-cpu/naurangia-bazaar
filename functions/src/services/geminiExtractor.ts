import crypto from 'node:crypto';
import { FieldValue } from 'firebase-admin/firestore';
import { GoogleGenAI } from '@google/genai';
import { getDb } from '../config/firebase.js';
import {
  ExtractedProductCandidate,
  GeminiExtractionResponse,
  GeminiExtractionResponseSchema,
  SUPPORTED_UNITS,
} from '../types/aiListing.js';
import { createGeminiClient } from './geminiClient.js';
import { normalizeUnit } from './fileProcessor/documentParser.js';
import { estimateGeminiCostUsd } from './authAndQuota.js';

export interface ActiveCategoryRef {
  categoryId: string;
  nameEn: string;
  nameHi: string;
}

export interface MultimodalImageInput {
  fileName: string;
  mimeType: 'image/jpeg' | 'image/png' | 'image/webp';
  buffer: Buffer;
}

const PROMPT_VERSION = 'v1-naurangia-ai-2026-12';
const CACHE_TTL_MS = 7 * 24 * 60 * 60 * 1000;

export const PRODUCT_EXTRACTION_JSON_SCHEMA = {
  type: 'object',
  properties: {
    products: {
      type: 'array',
      description: 'Extracted product listing candidates.',
      items: {
        type: 'object',
        properties: {
          name: { type: 'string', description: 'Clean English product title without unit' },
          nameHi: { type: 'string', description: 'Hindi script (Devanagari) product name' },
          brand: { type: 'string', description: 'Brand or Local if unbranded' },
          suggestedCategoryId: { type: 'string', description: 'Best matching categoryId from supplied catalog' },
          suggestedCategoryName: { type: 'string', description: 'Matched category English name' },
          categoryConfidence: { type: 'number', description: '0 to 1 confidence' },
          price: { type: 'number', description: 'Selling price in INR (0 if missing)' },
          mrp: { type: ['number', 'null'], description: 'MRP in INR if available, else null' },
          quantity: { type: 'number', description: 'Numeric pack weight/count > 0' },
          unit: {
            type: 'string',
            enum: [...SUPPORTED_UNITS],
            description: 'Normalized pack unit',
          },
          availableStockCount: { type: 'integer', description: 'Estimated stock count >= 0' },
          stockStatus: {
            type: 'string',
            enum: ['in_stock', 'low_stock', 'out_of_stock'],
          },
          description: { type: 'string', description: 'Concise factual product description <= 220 chars' },
          matchedImageFileName: {
            type: 'string',
            description: 'Exact filename from uploaded images list if matched, else empty string',
          },
          imageMatchConfidence: { type: 'number', description: '0 to 1 confidence' },
          confidence: { type: 'number', description: 'Overall extraction confidence 0..1' },
          rawTextSnippet: { type: 'string', description: 'Source row/line excerpt' },
          missingFields: {
            type: 'array',
            items: { type: 'string' },
            description: 'Missing critical fields e.g. price, brand, quantity, unit, image',
          },
        },
        required: [
          'name',
          'brand',
          'suggestedCategoryId',
          'suggestedCategoryName',
          'price',
          'quantity',
          'unit',
          'description',
          'matchedImageFileName',
          'confidence',
        ],
      },
    },
    warnings: {
      type: 'array',
      items: { type: 'string' },
    },
  },
  required: ['products', 'warnings'],
};

export async function loadActiveCategories(): Promise<ActiveCategoryRef[]> {
  const db = getDb();
  const snap = await db
    .collection('categories')
    .where('isActive', '==', true)
    .get();
  return snap.docs.map((d) => {
    const data = d.data();
    return {
      categoryId: String(data.categoryId ?? d.id),
      nameEn: String(data.nameEn ?? ''),
      nameHi: String(data.nameHi ?? ''),
    };
  });
}

export function fallbackMatchCategory(
  productText: string,
  categories: ActiveCategoryRef[],
): { categoryId: string; categoryName: string; confidence: number } {
  if (categories.length === 0) {
    return {
      categoryId: 'cat-grocery',
      categoryName: 'Grocery',
      confidence: 0.35,
    };
  }
  const haystack = productText.toLowerCase();
  const keywordMap: Array<[string[], string[]]> = [
    [['milk', 'doodh', 'paneer', 'curd', 'dahi', 'butter', 'cheese', 'ghee', 'amul', 'mother dairy'], ['dairy', 'milk']],
    [['atta', 'rice', 'chawal', 'dal', 'sugar', 'cheeni', 'oil', 'tel', 'salt', 'namak', 'masala', 'tea', 'chai', 'biscuit', 'noodle', 'maggi'], ['grocery', 'kirana', 'staples', 'food']],
    [['apple', 'banana', 'mango', 'potato', 'aloo', 'onion', 'pyaz', 'tomato', 'tamatar', 'vegetable', 'sabzi', 'fruit'], ['vegetable', 'fruit', 'produce', 'fresh']],
    [['soap', 'shampoo', 'cream', 'toothpaste', 'surf', 'detergent', 'cleaner', 'vim', 'harpic'], ['personal', 'care', 'household', 'cleaning', 'hygiene']],
    [['cola', 'pepsi', 'coke', 'juice', 'chips', 'lays', 'kurkure', 'chocolate', 'drink', 'water'], ['snack', 'beverage', 'drink']],
    [['tablet', 'syrup', 'paracetamol', 'medicine', 'bandage', 'medical'], ['medical', 'pharma', 'health']],
    [['shirt', 't-shirt', 'jeans', 'kurta', 'saree', 'shoes', 'cloth', 'apparel'], ['fashion', 'clothing', 'apparel', 'garment']],
    [['charger', 'cable', 'earphone', 'bulb', 'led', 'switch', 'mobile', 'fan'], ['electronic', 'electrical', 'hardware']],
  ];

  for (const cat of categories) {
    const label = `${cat.nameEn} ${cat.nameHi} ${cat.categoryId}`.toLowerCase();
    for (const word of label.split(/[^a-z0-9]+/)) {
      if (word.length >= 3 && haystack.includes(word)) {
        return {
          categoryId: cat.categoryId,
          categoryName: cat.nameEn,
          confidence: 0.85,
        };
      }
    }
  }

  for (const [productTerms, categoryTerms] of keywordMap) {
    if (productTerms.some((t) => haystack.includes(t))) {
      for (const cat of categories) {
        const label = `${cat.nameEn} ${cat.categoryId}`.toLowerCase();
        if (categoryTerms.some((ct) => label.includes(ct))) {
          return {
            categoryId: cat.categoryId,
            categoryName: cat.nameEn,
            confidence: 0.78,
          };
        }
      }
    }
  }

  const first = categories[0]!;
  return {
    categoryId: first.categoryId,
    categoryName: first.nameEn,
    confidence: 0.4,
  };
}

export function sanitizeAndComputeMissingFields(
  raw: ExtractedProductCandidate,
  categories: ActiveCategoryRef[],
): ExtractedProductCandidate {
  const missing = new Set<string>(
    (raw.missingFields ?? []).filter((f) =>
      ['name', 'price', 'brand', 'category', 'quantity', 'unit', 'image', 'description'].includes(f),
    ),
  );

  const normalizedUnit = normalizeUnit(raw.unit);
  const price = Number.isFinite(raw.price) && raw.price >= 0 ? raw.price : 0;
  let mrp: number | null =
    raw.mrp !== null && Number.isFinite(raw.mrp) && raw.mrp >= price
      ? raw.mrp
      : null;
  if (mrp !== null && price === 0) {
    mrp = null;
  }

  if (price <= 0) missing.add('price');
  const cleanBrand = raw.brand.trim() || 'Local';
  if (!raw.brand.trim() || raw.brand.trim().toLowerCase() === 'unknown') {
    missing.add('brand');
  }
  const cleanQty = Number.isFinite(raw.quantity) && raw.quantity > 0 ? raw.quantity : 1;

  // Verify suggestedCategoryId exists in Firestore categories
  let categoryId = raw.suggestedCategoryId.trim();
  let categoryName = raw.suggestedCategoryName.trim();
  let categoryConfidence = raw.categoryConfidence;
  const matchedCat = categories.find(
    (c) =>
      c.categoryId === categoryId ||
      c.nameEn.toLowerCase() === categoryName.toLowerCase(),
  );
  if (matchedCat) {
    categoryId = matchedCat.categoryId;
    categoryName = matchedCat.nameEn;
  } else {
    const fb = fallbackMatchCategory(
      `${raw.name} ${cleanBrand} ${raw.suggestedCategoryName}`,
      categories,
    );
    categoryId = fb.categoryId;
    categoryName = fb.categoryName;
    categoryConfidence = Math.min(categoryConfidence, fb.confidence);
  }
  if (!categoryId) missing.add('category');

  const desc = raw.description.trim().slice(0, 500);
  if (!desc) missing.add('description');

  return {
    ...raw,
    name: raw.name.trim().slice(0, 140),
    nameHi: raw.nameHi.trim().slice(0, 140),
    brand: cleanBrand.slice(0, 80),
    suggestedCategoryId: categoryId,
    suggestedCategoryName: categoryName,
    categoryConfidence,
    price,
    mrp,
    quantity: cleanQty,
    unit: normalizedUnit,
    availableStockCount: Math.max(0, Math.round(raw.availableStockCount ?? 10)),
    description: desc,
    missingFields: Array.from(missing),
  };
}

function parseJsonSafe(rawText: string | null | undefined): unknown {
  if (!rawText) {
    throw new Error('Gemini returned empty text output.');
  }
  const cleaned = rawText
    .trim()
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();
  return JSON.parse(cleaned);
}

export async function extractProductsWithGemini(params: {
  textPayload?: string;
  pdfBuffer?: Buffer;
  images?: MultimodalImageInput[];
  categories: ActiveCategoryRef[];
  shopName: string;
  model?: string;
  aiClient?: GoogleGenAI;
  bypassCache?: boolean;
}): Promise<{
  result: GeminiExtractionResponse;
  tokensUsed: number;
  estimatedCostUsd: number;
  cachedHit: boolean;
}> {
  const model = params.model || process.env.GEMINI_TEXT_MODEL || 'gemini-helium';
  const categoriesJson = JSON.stringify(params.categories);
  const imageNames = (params.images ?? []).map((img) => img.fileName);

  // Build deterministic cache key for identical text/PDF/image inputs
  const hash = crypto.createHash('sha256');
  hash.update(PROMPT_VERSION);
  hash.update(model);
  hash.update(categoriesJson);
  hash.update(params.textPayload ?? '');
  if (params.pdfBuffer) hash.update(params.pdfBuffer);
  for (const img of params.images ?? []) {
    hash.update(img.fileName);
    hash.update(img.buffer);
  }
  const cacheKey = hash.digest('hex');

  if (!params.bypassCache) {
    try {
      const db = getDb();
      const cachedSnap = await db
        .collection('ai_extraction_cache')
        .doc(cacheKey)
        .get();
      if (cachedSnap.exists) {
        const cached = cachedSnap.data() ?? {};
        const expiresAt = Number(cached.expiresAtMs ?? 0);
        if (expiresAt > Date.now() && cached.response) {
          const parsed = GeminiExtractionResponseSchema.safeParse(cached.response);
          if (parsed.success) {
            return {
              result: {
                products: parsed.data.products.map((p) =>
                  sanitizeAndComputeMissingFields(p, params.categories),
                ),
                warnings: parsed.data.warnings,
              },
              tokensUsed: 0,
              estimatedCostUsd: 0,
              cachedHit: true,
            };
          }
        }
      }
    } catch {
      // Cache lookup failure should not block extraction
    }
  }

  const ai = params.aiClient ?? createGeminiClient();
  const systemPrompt = [
    'You are the Naurangia Bazaar AI Catalog Extractor for local Indian retail shops in Naurangia Chauraha, Uttar Pradesh.',
    `Shop Name: ${params.shopName}`,
    `Available Categories (choose ONLY exact categoryId from this list): ${categoriesJson}`,
    `Supported units (MUST choose one): ${SUPPORTED_UNITS.join(', ')}`,
    imageNames.length > 0
      ? `Uploaded Image Files available to match by filename or visual inspection: ${imageNames.join(', ')}`
      : 'No standalone image filenames supplied.',
    'Rules:',
    '1. Extract real products faithfully without inventing fake prices or fake MRP. If selling price is absent, set price=0 and add "price" to missingFields.',
    '2. Generate accurate Hindi translation (nameHi) in Devanagari script and a factual concise English/Hindi-friendly description (<=220 chars).',
    '3. If images are attached, inspect product labels, brand, weight/pack size, and MRP directly from packaging, and set matchedImageFileName to the best matching uploaded filename.',
    '4. Never approve or publish anything. Output strict JSON matching the schema.',
  ].join('\n');

  const inputBlocks: Array<Record<string, unknown>> = [
    {
      type: 'text',
      text: params.textPayload?.trim()
        ? `Extract structured catalog items from the following supplier/shop data:\n\n${params.textPayload}`
        : 'Inspect the attached product images or document and extract structured catalog items.',
    },
  ];

  if (params.pdfBuffer) {
    inputBlocks.push({
      type: 'document',
      data: params.pdfBuffer.toString('base64'),
      mime_type: 'application/pdf',
    });
  }

  for (const img of (params.images ?? []).slice(0, 12)) {
    inputBlocks.push({
      type: 'text',
      text: `Image filename: "${img.fileName}"`,
    });
    inputBlocks.push({
      type: 'image',
      data: img.buffer.toString('base64'),
      mime_type: img.mimeType,
    });
  }

  const interaction = await ai.interactions.create({
    model,
    system_instruction: systemPrompt,
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    input: inputBlocks as any,
    store: false,
    response_format: {
      type: 'text',
      mime_type: 'application/json',
      schema: PRODUCT_EXTRACTION_JSON_SCHEMA,
    },
  });

  const parsedRaw = parseJsonSafe(interaction.output_text);
  const validated = GeminiExtractionResponseSchema.safeParse(parsedRaw);
  if (!validated.success) {
    throw new Error(
      `Gemini output failed server-side schema validation: ${validated.error.message}`,
    );
  }

  const sanitized: GeminiExtractionResponse = {
    products: validated.data.products.map((p) =>
      sanitizeAndComputeMissingFields(p, params.categories),
    ),
    warnings: validated.data.warnings,
  };

  const tokensUsed = Number(interaction.usage?.total_tokens ?? 0);
  const estimatedCostUsd = estimateGeminiCostUsd(model, tokensUsed);

  // Persist to cache for repeat uploads / retry recovery
  if (!params.bypassCache) {
    try {
      const db = getDb();
      await db
        .collection('ai_extraction_cache')
        .doc(cacheKey)
        .set({
          cacheKey,
          model,
          response: sanitized,
          expiresAtMs: Date.now() + CACHE_TTL_MS,
          createdAt: FieldValue.serverTimestamp(),
        });
    } catch {
      // Non-fatal cache write failure
    }
  }

  return {
    result: sanitized,
    tokensUsed,
    estimatedCostUsd,
    cachedHit: false,
  };
}

export interface SellerChatAssistantResponse {
  replyEn: string;
  replyHi: string;
  extractedProducts: ExtractedProductCandidate[];
  tokensUsed: number;
  estimatedCostUsd: number;
}

export const SELLER_CHAT_JSON_SCHEMA = {
  type: 'object',
  properties: {
    replyEn: { type: 'string' },
    replyHi: { type: 'string' },
    extractedProducts: PRODUCT_EXTRACTION_JSON_SCHEMA.properties.products,
  },
  required: ['replyEn', 'replyHi', 'extractedProducts'],
};

const SellerChatZodSchema = {
  parse(raw: unknown): {
    replyEn: string;
    replyHi: string;
    extractedProducts: ExtractedProductCandidate[];
  } {
    if (!raw || typeof raw !== 'object') {
      throw new Error('Invalid chat response object');
    }
    const obj = raw as Record<string, unknown>;
    const productsResult = GeminiExtractionResponseSchema.shape.products.safeParse(
      obj.extractedProducts ?? [],
    );
    if (!productsResult.success) {
      throw new Error(productsResult.error.message);
    }
    return {
      replyEn: String(obj.replyEn ?? '').trim().slice(0, 1000),
      replyHi: String(obj.replyHi ?? '').trim().slice(0, 1000),
      extractedProducts: productsResult.data,
    };
  },
};

export async function runSellerAiChat(params: {
  message: string;
  categories: ActiveCategoryRef[];
  shopName: string;
  images?: MultimodalImageInput[];
  model?: string;
  aiClient?: GoogleGenAI;
}): Promise<SellerChatAssistantResponse> {
  const model = params.model || process.env.GEMINI_TEXT_MODEL || 'gemini-helium';
  const ai = params.aiClient ?? createGeminiClient();
  const categoriesJson = JSON.stringify(params.categories);

  const systemPrompt = [
    'You are the Naurangia Bazaar AI Product Assistant helping local shopkeepers list products accurately.',
    `Shop: ${params.shopName}. Available Categories: ${categoriesJson}. Units: ${SUPPORTED_UNITS.join(', ')}.`,
    'Respond politely in BOTH simple English (replyEn) and simple Hindi (replyHi).',
    'If the shopkeeper mentions any product names, prices, pack sizes, or attaches product photos, extract them into extractedProducts using exact categoryId and supported unit. Never fabricate prices; set price=0 and mark missingFields=["price"] if unstated.',
  ].join('\n');

  const inputBlocks: Array<Record<string, unknown>> = [
    { type: 'text', text: params.message.trim() },
  ];
  for (const img of (params.images ?? []).slice(0, 6)) {
    inputBlocks.push({ type: 'text', text: `Attached photo: ${img.fileName}` });
    inputBlocks.push({
      type: 'image',
      data: img.buffer.toString('base64'),
      mime_type: img.mimeType,
    });
  }

  const interaction = await ai.interactions.create({
    model,
    system_instruction: systemPrompt,
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    input: inputBlocks as any,
    store: false,
    response_format: {
      type: 'text',
      mime_type: 'application/json',
      schema: SELLER_CHAT_JSON_SCHEMA,
    },
  });

  const parsed = SellerChatZodSchema.parse(parseJsonSafe(interaction.output_text));
  const tokensUsed = Number(interaction.usage?.total_tokens ?? 0);

  return {
    replyEn: parsed.replyEn,
    replyHi: parsed.replyHi,
    extractedProducts: parsed.extractedProducts.map((p) =>
      sanitizeAndComputeMissingFields(p, params.categories),
    ),
    tokensUsed,
    estimatedCostUsd: estimateGeminiCostUsd(model, tokensUsed),
  };
}
