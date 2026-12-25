import { z } from 'zod';

export const SUPPORTED_UNITS = [
  'kg',
  'g',
  'litre',
  'ml',
  'pcs',
  'pack',
  'dozen',
  'box',
  'bottle',
  'bag',
] as const;

export type SupportedUnit = (typeof SUPPORTED_UNITS)[number];

export const STOCK_STATUSES = ['in_stock', 'low_stock', 'out_of_stock'] as const;
export type StockStatus = (typeof STOCK_STATUSES)[number];

export const IMPORT_JOB_STATUSES = [
  'UPLOADED',
  'PROCESSING',
  'DRAFT',
  'SELLER_CONFIRMED',
  'PENDING_ADMIN_REVIEW',
  'APPROVED',
  'PUBLISHED',
  'NEEDS_CORRECTION',
  'REJECTED',
  'FAILED',
  'ARCHIVED',
] as const;

export type ImportJobStatus = (typeof IMPORT_JOB_STATUSES)[number];

export const IMPORT_SOURCE_TYPES = [
  'xlsx',
  'csv',
  'pdf',
  'txt',
  'zip',
  'images',
  'chat',
  'mixed',
] as const;

export type ImportSourceType = (typeof IMPORT_SOURCE_TYPES)[number];

export interface UploadedFileManifest {
  fileId: string;
  originalName: string;
  sanitizedName: string;
  detectedMimeType: string;
  extension: string;
  sizeBytes: number;
  storagePath: string;
  sha256: string;
  kind: 'document' | 'archive' | 'image';
  extractedTextChars?: number;
}

export interface DuplicateCandidate {
  productId: string;
  shopProductName: string;
  brand: string;
  price: number;
  similarityScore: number;
  matchReason: string;
}

export const ExtractedProductSchema = z.object({
  name: z.string().trim().min(1).max(140),
  nameHi: z.string().trim().max(140).default(''),
  brand: z.string().trim().min(1).max(80).default('Local'),
  suggestedCategoryId: z.string().trim().max(128).default(''),
  suggestedCategoryName: z.string().trim().max(80).default('Grocery'),
  categoryConfidence: z.number().min(0).max(1).default(0.5),
  price: z.number().nonnegative().max(10_000_000).default(0),
  mrp: z.number().nonnegative().max(10_000_000).nullable().default(null),
  quantity: z.number().positive().max(100_000).default(1),
  unit: z.enum(SUPPORTED_UNITS).default('pcs'),
  availableStockCount: z.number().int().min(0).max(1_000_000).default(10),
  stockStatus: z.enum(STOCK_STATUSES).default('in_stock'),
  description: z.string().trim().max(500).default(''),
  matchedImageFileName: z.string().trim().max(180).default(''),
  imageMatchConfidence: z.number().min(0).max(1).default(0),
  confidence: z.number().min(0).max(1).default(0.75),
  rawTextSnippet: z.string().trim().max(400).default(''),
  missingFields: z.array(z.string().trim().max(40)).max(20).default([]),
});

export type ExtractedProductCandidate = z.infer<typeof ExtractedProductSchema>;

export const GeminiExtractionResponseSchema = z.object({
  products: z.array(ExtractedProductSchema).max(200),
  warnings: z.array(z.string().max(240)).max(50).default([]),
});

export type GeminiExtractionResponse = z.infer<typeof GeminiExtractionResponseSchema>;

export interface AiRuntimeConfig {
  enabled: boolean;
  monthlyBudgetUsd: number;
  maxSellerDailyJobs: number;
  maxSellerDailyAiItems: number;
  maxSellerDailyEnhancements: number;
  enableNanoBananaEnhance: boolean;
  textModel: string;
  imageModel: string;
}

export const DEFAULT_AI_CONFIG: AiRuntimeConfig = {
  enabled: true,
  monthlyBudgetUsd: Number(process.env.AI_MONTHLY_BUDGET_USD || '10.0'),
  maxSellerDailyJobs: Number(process.env.AI_MAX_SELLER_DAILY_JOBS || '10'),
  maxSellerDailyAiItems: Number(process.env.AI_MAX_SELLER_DAILY_AI_ITEMS || '150'),
  maxSellerDailyEnhancements: Number(
    process.env.AI_MAX_SELLER_DAILY_ENHANCEMENTS || '40',
  ),
  enableNanoBananaEnhance:
    process.env.AI_ENABLE_NANOBANANA_ENHANCE !== 'false',
  textModel: process.env.GEMINI_TEXT_MODEL || 'gemini-helium',
  imageModel: process.env.GEMINI_IMAGE_MODEL || 'gemini-nano-banana-3',
};

export function buildComparisonKey(
  brand: string,
  name: string,
  quantity: number,
  unit: string,
): string {
  const normalize = (s: string) =>
    s
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, ' ')
      .trim()
      .replace(/\s+/g, '-');
  const qtyText = Number.isInteger(quantity)
    ? String(quantity)
    : quantity.toFixed(2).replace(/\.?0+$/, '');
  return `${normalize(brand)}_${normalize(name)}_${qtyText}_${normalize(unit)}`.slice(
    0,
    240,
  );
}
