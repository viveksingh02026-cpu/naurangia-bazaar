import path from 'node:path';
import {
  buildComparisonKey,
  DuplicateCandidate,
  ExtractedProductCandidate,
} from '../types/aiListing.js';

export interface UploadedImageCandidate {
  fileName: string;
  entryPath: string;
  storagePath: string;
  url: string;
}

export interface ExistingProductSummary {
  productId: string;
  name: string;
  brand: string;
  price: number;
  quantity: number;
  unit: string;
  comparisonKey: string;
}

function tokenize(raw: string): Set<string> {
  return new Set(
    raw
      .toLowerCase()
      .replace(/\.[a-z0-9]{2,5}$/i, '')
      .split(/[^a-z0-9]+/)
      .map((t) => t.trim())
      .filter((t) => t.length >= 2),
  );
}

function jaccardSimilarity(a: Set<string>, b: Set<string>): number {
  if (a.size === 0 || b.size === 0) return 0;
  let intersection = 0;
  for (const token of a) {
    if (b.has(token)) intersection++;
  }
  const union = a.size + b.size - intersection;
  return union === 0 ? 0 : intersection / union;
}

export function matchImageForCandidate(
  candidate: ExtractedProductCandidate,
  uploadedImages: UploadedImageCandidate[],
): { matched: UploadedImageCandidate | null; confidence: number } {
  if (uploadedImages.length === 0) {
    return { matched: null, confidence: 0 };
  }

  const hint = candidate.matchedImageFileName.trim().toLowerCase();
  if (hint) {
    const exact = uploadedImages.find(
      (img) =>
        img.fileName.toLowerCase() === hint ||
        path.posix.basename(img.entryPath).toLowerCase() === hint ||
        img.entryPath.toLowerCase().endsWith(hint),
    );
    if (exact) {
      return {
        matched: exact,
        confidence: Math.max(0.85, candidate.imageMatchConfidence || 0.9),
      };
    }
  }

  const productTokens = tokenize(
    `${candidate.brand} ${candidate.name} ${candidate.quantity}${candidate.unit}`,
  );
  let bestImg: UploadedImageCandidate | null = null;
  let bestScore = 0;

  for (const img of uploadedImages) {
    const imgTokens = tokenize(`${img.entryPath} ${img.fileName}`);
    const score = jaccardSimilarity(productTokens, imgTokens);
    if (score > bestScore) {
      bestScore = score;
      bestImg = img;
    }
  }

  if (bestImg && bestScore >= 0.34) {
    return {
      matched: bestImg,
      confidence: Number(Math.min(0.95, 0.45 + bestScore * 0.55).toFixed(2)),
    };
  }

  return { matched: null, confidence: 0 };
}

export function detectDuplicatesForCandidate(
  candidate: ExtractedProductCandidate,
  existingProducts: ExistingProductSummary[],
): DuplicateCandidate[] {
  const candidateKey = buildComparisonKey(
    candidate.brand,
    candidate.name,
    candidate.quantity,
    candidate.unit,
  );
  const candidateTokens = tokenize(`${candidate.brand} ${candidate.name}`);
  const alerts: DuplicateCandidate[] = [];

  for (const existing of existingProducts) {
    const existingKey =
      existing.comparisonKey.trim() ||
      buildComparisonKey(
        existing.brand,
        existing.name,
        existing.quantity,
        existing.unit,
      );

    if (candidateKey === existingKey) {
      alerts.push({
        productId: existing.productId,
        shopProductName: existing.name,
        brand: existing.brand,
        price: existing.price,
        similarityScore: 1,
        matchReason: 'Exact brand, product name & pack size match in your shop',
      });
      continue;
    }

    const existingTokens = tokenize(`${existing.brand} ${existing.name}`);
    const sim = jaccardSimilarity(candidateTokens, existingTokens);
    const samePack =
      existing.unit.toLowerCase() === candidate.unit.toLowerCase() &&
      Math.abs(existing.quantity - candidate.quantity) < 0.01;

    if (sim >= 0.65 || (sim >= 0.5 && samePack)) {
      alerts.push({
        productId: existing.productId,
        shopProductName: existing.name,
        brand: existing.brand,
        price: existing.price,
        similarityScore: Number(sim.toFixed(2)),
        matchReason: samePack
          ? 'Similar product name & matching pack size in your shop'
          : 'High name similarity with existing shop product',
      });
    }
  }

  alerts.sort((a, b) => b.similarityScore - a.similarityScore);
  return alerts.slice(0, 5);
}
