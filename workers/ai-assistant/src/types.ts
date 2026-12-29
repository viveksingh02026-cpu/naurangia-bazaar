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
export type StockStatus = 'in_stock' | 'low_stock' | 'out_of_stock';

export interface Env {
  GEMINI_API_KEY: string;
  FIREBASE_PROJECT_ID?: string;
  GEMINI_MODEL?: string;
  ALLOWED_ORIGIN?: string;
  MAX_PAYLOAD_BYTES?: string;
}

export interface CategoryRef {
  categoryId: string;
  nameEn: string;
  nameHi: string;
}

export interface IncomingFilePayload {
  fileName: string;
  claimedMimeType?: string;
  base64Content?: string;
}

export interface ChatRequestBody {
  message?: string;
  createDraftJob?: boolean;
  shopId?: string;
  shopName?: string;
  sellerNotes?: string;
  categories?: CategoryRef[];
  images?: IncomingFilePayload[];
}

export interface ExtractRequestBody {
  shopId?: string;
  shopName?: string;
  sellerNotes?: string;
  categories?: CategoryRef[];
  files?: IncomingFilePayload[];
}

export interface ExtractedProductCandidate {
  name: string;
  nameHi: string;
  brand: string;
  suggestedCategoryId: string;
  suggestedCategoryName: string;
  categoryConfidence: number;
  price: number;
  mrp: number | null;
  quantity: number;
  unit: SupportedUnit;
  availableStockCount: number;
  stockStatus: StockStatus;
  description: string;
  matchedImageFileName: string;
  imageMatchConfidence: number;
  confidence: number;
  rawTextSnippet: string;
  missingFields: string[];
}

export interface VerifiedFirebaseToken {
  uid: string;
  email: string;
  emailVerified: boolean;
  claims: Record<string, unknown>;
}

export interface CallerProfile {
  uid: string;
  role: string;
  shopId: string;
  shopName: string;
  isAuthorized: boolean;
  aiEnabled: boolean;
  reason?: string;
}
