import { sanitizeExtractedProduct } from './parsers.ts';
import { SUPPORTED_UNITS } from './types.ts';
import type { CategoryRef, ExtractedProductCandidate } from './types.ts';

export interface GeminiInlinePart {
  fileName: string;
  mimeType: string;
  base64Data: string;
}

export interface GeminiChatOutput {
  replyEn: string;
  replyHi: string;
  extractedProducts: ExtractedProductCandidate[];
  warnings: string[];
  tokensUsed: number;
  model: string;
}

export interface GeminiExtractOutput {
  extractedProducts: ExtractedProductCandidate[];
  warnings: string[];
  tokensUsed: number;
  model: string;
}

const PRODUCT_ITEM_SCHEMA = {
  type: 'OBJECT',
  properties: {
    name: { type: 'STRING' },
    nameHi: { type: 'STRING' },
    brand: { type: 'STRING' },
    suggestedCategoryId: { type: 'STRING' },
    suggestedCategoryName: { type: 'STRING' },
    categoryConfidence: { type: 'NUMBER' },
    price: { type: 'NUMBER' },
    mrp: { type: 'NUMBER', nullable: true },
    quantity: { type: 'NUMBER' },
    unit: { type: 'STRING', enum: [...SUPPORTED_UNITS] },
    availableStockCount: { type: 'INTEGER' },
    stockStatus: { type: 'STRING', enum: ['in_stock', 'low_stock', 'out_of_stock'] },
    description: { type: 'STRING' },
    matchedImageFileName: { type: 'STRING' },
    confidence: { type: 'NUMBER' },
    rawTextSnippet: { type: 'STRING' },
    missingFields: { type: 'ARRAY', items: { type: 'STRING' } },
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
};

const SELLER_CHAT_SCHEMA = {
  type: 'OBJECT',
  properties: {
    replyEn: { type: 'STRING' },
    replyHi: { type: 'STRING' },
    extractedProducts: { type: 'ARRAY', items: PRODUCT_ITEM_SCHEMA },
    warnings: { type: 'ARRAY', items: { type: 'STRING' } },
  },
  required: ['replyEn', 'replyHi', 'extractedProducts'],
};

const BULK_EXTRACT_SCHEMA = {
  type: 'OBJECT',
  properties: {
    products: { type: 'ARRAY', items: PRODUCT_ITEM_SCHEMA },
    warnings: { type: 'ARRAY', items: { type: 'STRING' } },
  },
  required: ['products', 'warnings'],
};

export function parseGeminiJsonText(rawText: string): Record<string, unknown> {
  const cleaned = rawText
    .trim()
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();
  const parsed = JSON.parse(cleaned);
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new Error('Gemini output was not a JSON object.');
  }
  return parsed as Record<string, unknown>;
}

async function callGeminiGenerateContent(params: {
  apiKey: string;
  model: string;
  systemInstruction: string;
  parts: Array<Record<string, unknown>>;
  responseSchema: Record<string, unknown>;
  fetchImpl?: typeof fetch;
}): Promise<{ json: Record<string, unknown>; tokensUsed: number }> {
  const fetchImpl = params.fetchImpl ?? fetch;
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(params.model)}:generateContent`;

  const res = await fetchImpl(endpoint, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'x-goog-api-key': params.apiKey,
    },
    body: JSON.stringify({
      systemInstruction: {
        parts: [{ text: params.systemInstruction }],
      },
      contents: [
        {
          role: 'user',
          parts: params.parts,
        },
      ],
      generationConfig: {
        temperature: 0.2,
        responseMimeType: 'application/json',
        responseSchema: params.responseSchema,
      },
    }),
  });

  if (!res.ok) {
    const errText = await res.text().catch(() => '');
    throw new Error(`Gemini API HTTP ${res.status}: ${errText.slice(0, 260)}`);
  }

  const data = (await res.json()) as {
    candidates?: Array<{
      content?: { parts?: Array<{ text?: string }> };
    }>;
    usageMetadata?: { totalTokenCount?: number };
  };

  const text = (data.candidates?.[0]?.content?.parts ?? [])
    .map((p) => p.text ?? '')
    .join('')
    .trim();
  if (!text) {
    throw new Error('Gemini returned empty response text.');
  }

  return {
    json: parseGeminiJsonText(text),
    tokensUsed: Number(data.usageMetadata?.totalTokenCount ?? 0),
  };
}

export async function runGeminiSellerChat(params: {
  apiKey: string;
  model: string;
  shopName: string;
  message: string;
  sellerNotes?: string;
  categories: CategoryRef[];
  images: GeminiInlinePart[];
  fetchImpl?: typeof fetch;
}): Promise<GeminiChatOutput> {
  const categoriesJson = JSON.stringify(params.categories);
  const imageNames = params.images.map((i) => i.fileName);

  const systemInstruction = [
    'You are the Naurangia Bazaar AI Product Assistant helping local Indian shopkeepers in Naurangia Chauraha, UP list products accurately.',
    `Shop Name: ${params.shopName}`,
    `Available Categories (choose ONLY an exact categoryId from this list): ${categoriesJson}`,
    `Supported units (MUST choose one): ${SUPPORTED_UNITS.join(', ')}`,
    imageNames.length > 0
      ? `Attached photo filenames: ${imageNames.join(', ')}`
      : 'No photos attached.',
    'Rules:',
    '1. Understand English, Hindi, and Hinglish (e.g. "Aashirvaad aata 5kg 245 rupay", "sarson tel 1L MRP 190 rate 165").',
    '2. Reply warmly and concisely in BOTH simple English (replyEn) and simple Hindi Devanagari (replyHi).',
    '3. Extract every mentioned or visible product into extractedProducts without inventing fake prices or fake MRP. If selling price is missing, set price=0 and add "price" to missingFields.',
    '4. Always provide clean English title (name), Hindi title in Devanagari (nameHi), brand ("Local" if unbranded), quantity, normalized unit, concise description (<=220 chars), and matchedImageFileName when a photo matches.',
  ].join('\n');

  const parts: Array<Record<string, unknown>> = [
    {
      text: [
        params.message.trim() || 'Identify the products in the attached photo(s).',
        params.sellerNotes?.trim() ? `Seller Notes: ${params.sellerNotes.trim()}` : '',
      ]
        .filter(Boolean)
        .join('\n\n'),
    },
  ];

  for (const img of params.images.slice(0, 6)) {
    parts.push({ text: `Image filename: "${img.fileName}"` });
    parts.push({
      inlineData: {
        mimeType: img.mimeType,
        data: img.base64Data,
      },
    });
  }

  const { json, tokensUsed } = await callGeminiGenerateContent({
    apiKey: params.apiKey,
    model: params.model,
    systemInstruction,
    parts,
    responseSchema: SELLER_CHAT_SCHEMA,
    fetchImpl: params.fetchImpl,
  });

  const rawProducts = Array.isArray(json.extractedProducts) ? json.extractedProducts : [];
  const extractedProducts: ExtractedProductCandidate[] = [];
  for (const item of rawProducts) {
    if (item && typeof item === 'object') {
      const sanitized = sanitizeExtractedProduct(
        item as Record<string, unknown>,
        params.categories,
      );
      if (sanitized) extractedProducts.push(sanitized);
    }
  }

  const warnings = Array.isArray(json.warnings)
    ? json.warnings.map((w) => String(w)).filter(Boolean)
    : [];

  return {
    replyEn: String(json.replyEn ?? '').trim().slice(0, 1200) ||
      `Prepared ${extractedProducts.length} product candidate(s).`,
    replyHi: String(json.replyHi ?? '').trim().slice(0, 1200) ||
      `${extractedProducts.length} उत्पाद ड्राफ़्ट तैयार किए गए हैं।`,
    extractedProducts,
    warnings,
    tokensUsed,
    model: params.model,
  };
}

export async function runGeminiBulkExtract(params: {
  apiKey: string;
  model: string;
  shopName: string;
  textPayload: string;
  sellerNotes?: string;
  categories: CategoryRef[];
  attachments: GeminiInlinePart[];
  fetchImpl?: typeof fetch;
}): Promise<GeminiExtractOutput> {
  const categoriesJson = JSON.stringify(params.categories);
  const imageNames = params.attachments
    .filter((a) => a.mimeType.startsWith('image/'))
    .map((a) => a.fileName);

  const systemInstruction = [
    'You are the Naurangia Bazaar AI Catalog Extractor for local Indian retail shops.',
    `Shop Name: ${params.shopName}`,
    `Available Categories (choose ONLY exact categoryId): ${categoriesJson}`,
    `Supported units (MUST choose one): ${SUPPORTED_UNITS.join(', ')}`,
    imageNames.length > 0
      ? `Uploaded Image Files available to match: ${imageNames.join(', ')}`
      : 'No standalone image filenames supplied.',
    'Rules:',
    '1. Extract real products faithfully from spreadsheets, CSV/TXT, PDFs, bills, or packaging photos without inventing fake prices or fake MRP. If selling price is absent, set price=0 and add "price" to missingFields.',
    '2. Generate accurate Devanagari nameHi and concise description (<=220 chars).',
    '3. Match image filenames cleanly into matchedImageFileName when applicable.',
  ].join('\n');

  const promptText = [
    params.sellerNotes?.trim() ? `Seller Instructions: ${params.sellerNotes.trim()}` : '',
    params.textPayload.trim()
      ? `Extract structured catalog items from this supplier/shop data:\n\n${params.textPayload}`
      : 'Inspect the attached product images or PDF document and extract structured catalog items.',
  ]
    .filter(Boolean)
    .join('\n\n');

  const parts: Array<Record<string, unknown>> = [{ text: promptText }];
  for (const att of params.attachments.slice(0, 12)) {
    parts.push({ text: `Attachment filename: "${att.fileName}"` });
    parts.push({
      inlineData: {
        mimeType: att.mimeType,
        data: att.base64Data,
      },
    });
  }

  const { json, tokensUsed } = await callGeminiGenerateContent({
    apiKey: params.apiKey,
    model: params.model,
    systemInstruction,
    parts,
    responseSchema: BULK_EXTRACT_SCHEMA,
    fetchImpl: params.fetchImpl,
  });

  const rawProducts = Array.isArray(json.products) ? json.products : [];
  const extractedProducts: ExtractedProductCandidate[] = [];
  for (const item of rawProducts) {
    if (item && typeof item === 'object') {
      const sanitized = sanitizeExtractedProduct(
        item as Record<string, unknown>,
        params.categories,
      );
      if (sanitized) extractedProducts.push(sanitized);
    }
  }

  const warnings = Array.isArray(json.warnings)
    ? json.warnings.map((w) => String(w)).filter(Boolean)
    : [];

  return {
    extractedProducts,
    warnings,
    tokensUsed,
    model: params.model,
  };
}
