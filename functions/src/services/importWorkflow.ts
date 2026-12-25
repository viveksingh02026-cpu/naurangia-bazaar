import crypto from 'node:crypto';
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { DEFAULT_STORAGE_BUCKET, getDb, getFirebaseStorage } from '../config/firebase.js';
import {
  buildComparisonKey,
  ExtractedProductCandidate,
  ImportJobStatus,
  ImportSourceType,
  SUPPORTED_UNITS,
  UploadedFileManifest,
} from '../types/aiListing.js';
import {
  enforceAndReserveQuota,
  recordAiSpendActual,
  writeProductAuditLog,
} from './authAndQuota.js';
import {
  detectDuplicatesForCandidate,
  ExistingProductSummary,
  matchImageForCandidate,
  UploadedImageCandidate,
} from './catalogMatcher.js';
import {
  chunkTextIntoBatches,
  parseCsvBuffer,
  parsePdfBuffer,
  parseTxtBuffer,
  parseXlsxBuffer,
} from './fileProcessor/documentParser.js';
import { inspectImageMetadata } from './fileProcessor/imageMetadata.js';
import { validateUploadedBuffer } from './fileProcessor/mimeValidator.js';
import { extractSafeZipArchive } from './fileProcessor/zipExtractor.js';
import {
  ActiveCategoryRef,
  extractProductsWithGemini,
  loadActiveCategories,
  MultimodalImageInput,
} from './geminiExtractor.js';
import { enhanceProductImage } from './imageEnhancer.js';
import { assertValidStateTransition } from './stateMachine.js';

export interface IncomingFilePayload {
  fileName: string;
  claimedMimeType?: string;
  base64Content?: string;
  storagePath?: string;
}

export function buildStorageDownloadUrl(
  storagePath: string,
  downloadToken: string,
  bucketName: string = DEFAULT_STORAGE_BUCKET,
): string {
  const encodedPath = encodeURIComponent(storagePath);
  const emuHost = process.env.FIREBASE_STORAGE_EMULATOR_HOST;
  if (emuHost) {
    const cleanHost = emuHost.replace(/^https?:\/\//, '');
    return `http://${cleanHost}/v0/b/${bucketName}/o/${encodedPath}?alt=media&token=${downloadToken}`;
  }
  return `https://firebasestorage.googleapis.com/v0/b/${bucketName}/o/${encodedPath}?alt=media&token=${downloadToken}`;
}

async function saveBufferToStorage(params: {
  storagePath: string;
  buffer: Buffer;
  contentType: string;
  customMetadata?: Record<string, string>;
}): Promise<{ storagePath: string; downloadUrl: string }> {
  const token = crypto.randomUUID();
  try {
    const bucket = getFirebaseStorage().bucket(DEFAULT_STORAGE_BUCKET);
    const file = bucket.file(params.storagePath);
    await file.save(params.buffer, {
      resumable: false,
      contentType: params.contentType,
      metadata: {
        cacheControl: 'public, max-age=31536000',
        metadata: {
          ...params.customMetadata,
          firebaseStorageDownloadTokens: token,
        },
      },
    });
    return {
      storagePath: params.storagePath,
      downloadUrl: buildStorageDownloadUrl(params.storagePath, token, bucket.name),
    };
  } catch (err) {
    // Re-throw only if Storage is required and not mocked; callers may fallback cleanly if offline
    throw new Error(`Storage upload failed at ${params.storagePath}: ${(err as Error).message}`);
  }
}

async function readIncomingFileBuffer(
  payload: IncomingFilePayload,
  expectedShopId: string,
): Promise<Buffer> {
  if (payload.base64Content) {
    const clean = payload.base64Content.includes(',')
      ? payload.base64Content.split(',').pop() ?? ''
      : payload.base64Content;
    return Buffer.from(clean, 'base64');
  }
  if (payload.storagePath) {
    const expectedPrefix = `shops/${expectedShopId}/imports/`;
    if (
      !payload.storagePath.startsWith(expectedPrefix) ||
      payload.storagePath.includes('..') ||
      payload.storagePath.includes('\\')
    ) {
      throw new HttpsError(
        'permission-denied',
        'Storage path does not belong to your shop import directory.',
      );
    }
    const bucket = getFirebaseStorage().bucket(DEFAULT_STORAGE_BUCKET);
    const [contents] = await bucket.file(payload.storagePath).download();
    return contents;
  }
  throw new HttpsError(
    'invalid-argument',
    `File "${payload.fileName}" has neither base64Content nor storagePath.`,
  );
}

async function loadExistingShopProducts(
  shopId: string,
): Promise<ExistingProductSummary[]> {
  const db = getDb();
  const snap = await db
    .collection('products')
    .where('shopId', '==', shopId)
    .get();
  return snap.docs.map((doc) => {
    const d = doc.data();
    return {
      productId: String(d.productId ?? doc.id),
      name: String(d.name ?? ''),
      brand: String(d.brand ?? ''),
      price: Number(d.price ?? 0),
      quantity: Number(d.quantity ?? 1),
      unit: String(d.unit ?? 'pcs'),
      comparisonKey: String(d.comparisonKey ?? ''),
    };
  });
}

function resolveSourceType(manifests: UploadedFileManifest[]): ImportSourceType {
  if (manifests.length === 0) return 'chat';
  const exts = new Set(manifests.map((m) => m.extension));
  if (exts.size === 1) {
    const only = Array.from(exts)[0]!;
    if (only === 'xlsx' || only === 'csv' || only === 'pdf' || only === 'txt' || only === 'zip') {
      return only;
    }
    return 'images';
  }
  const allImages = Array.from(exts).every((e) =>
    ['jpg', 'jpeg', 'png', 'webp'].includes(e),
  );
  return allImages ? 'images' : 'mixed';
}

export async function processImportJob(params: {
  sellerUid: string;
  shopId: string;
  shopName: string;
  jobId?: string;
  files: IncomingFilePayload[];
  sellerNotes?: string;
  enhanceImages?: boolean;
  whiteBackground?: boolean;
  useAiBackgroundRemoval?: boolean;
}): Promise<{
  jobId: string;
  status: ImportJobStatus;
  totalItems: number;
  warnings: string[];
}> {
  if (params.files.length === 0 || params.files.length > 25) {
    throw new HttpsError(
      'invalid-argument',
      'Provide between 1 and 25 files per AI import job.',
    );
  }

  const db = getDb();
  const jobRef = params.jobId
    ? db.collection('product_import_jobs').doc(params.jobId)
    : db.collection('product_import_jobs').doc();
  const jobId = jobRef.id;

  const warnings: string[] = [];
  const manifests: UploadedFileManifest[] = [];
  const uploadedBuffers: Array<{
    manifest: UploadedFileManifest;
    buffer: Buffer;
  }> = [];

  // Step 1: Secure upload & magic-byte verification (never trust file extensions alone)
  for (const incoming of params.files) {
    const buffer = await readIncomingFileBuffer(incoming, params.shopId);
    const val = await validateUploadedBuffer({
      fileName: incoming.fileName,
      buffer,
      claimedMimeType: incoming.claimedMimeType,
    });
    if (!val.valid) {
      throw new HttpsError(
        'invalid-argument',
        `File rejected (${incoming.fileName}): ${val.reason ?? 'Invalid content'}`,
      );
    }

    const fileId = crypto.randomUUID().slice(0, 12);
    const rawStoragePath =
      incoming.storagePath ||
      `shops/${params.shopId}/imports/${jobId}/raw/${fileId}_${val.sanitizedName}`;

    if (!incoming.storagePath) {
      try {
        await saveBufferToStorage({
          storagePath: rawStoragePath,
          buffer,
          contentType: val.detectedMimeType,
          customMetadata: {
            sellerUid: params.sellerUid,
            shopId: params.shopId,
            jobId,
          },
        });
      } catch (storageErr) {
        warnings.push(
          `Raw storage archive fallback: ${(storageErr as Error).message}`,
        );
      }
    }

    const manifest: UploadedFileManifest = {
      fileId,
      originalName: incoming.fileName,
      sanitizedName: val.sanitizedName,
      detectedMimeType: val.detectedMimeType,
      extension: val.extension,
      sizeBytes: buffer.length,
      storagePath: rawStoragePath,
      sha256: val.sha256,
      kind: val.kind,
    };
    manifests.push(manifest);
    uploadedBuffers.push({ manifest, buffer });
  }

  // Step 2: Check quotas and create UPLOADED job doc, then transition UPLOADED -> PROCESSING
  const estEnhanceCount = params.enhanceImages ? Math.min(params.files.length, 20) : 0;
  const config = await enforceAndReserveQuota({
    shopId: params.shopId,
    jobsDelta: 1,
    itemsDelta: 1,
    enhancementsDelta: estEnhanceCount,
    estimatedCostUsd: 0.01,
  });

  const sourceType = resolveSourceType(manifests);
  await jobRef.set({
    jobId,
    sellerUid: params.sellerUid,
    shopId: params.shopId,
    status: 'UPLOADED',
    sourceType,
    files: manifests,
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
    errorMessage: '',
    aiModelUsed: config.textModel,
    estimatedTokens: 0,
    estimatedCostUsd: 0,
    sellerNotes: (params.sellerNotes ?? '').slice(0, 500),
    adminReviewNote: '',
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });

  await writeProductAuditLog({
    jobId,
    shopId: params.shopId,
    actorUid: params.sellerUid,
    actorRole: 'seller',
    action: 'job_created',
    fromStatus: '',
    toStatus: 'UPLOADED',
    details: `Uploaded ${manifests.length} file(s) (${sourceType}) verified via magic bytes.`,
  });

  assertValidStateTransition({
    from: 'UPLOADED',
    to: 'PROCESSING',
    actorRole: 'system',
  });
  await jobRef.update({
    status: 'PROCESSING',
    updatedAt: FieldValue.serverTimestamp(),
  });

  try {
    const [categories, existingProducts] = await Promise.all([
      loadActiveCategories(),
      loadExistingShopProducts(params.shopId),
    ]);

    const parsedTexts: string[] = [];
    const scannedPdfs: Array<{ fileName: string; buffer: Buffer }> = [];
    const rawImages: Array<{
      fileName: string;
      entryPath: string;
      mimeType: 'image/jpeg' | 'image/png' | 'image/webp';
      buffer: Buffer;
    }> = [];

    // Step 3: Extract ZIPs, parse docs, inspect images
    for (const { manifest, buffer } of uploadedBuffers) {
      if (manifest.extension === 'zip') {
        const zipResult = await extractSafeZipArchive(buffer);
        warnings.push(...zipResult.skippedWarnings);

        for (const docEntry of zipResult.documents) {
          if (docEntry.validation.extension === 'xlsx') {
            const parsed = await parseXlsxBuffer(docEntry.sanitizedName, docEntry.buffer);
            warnings.push(...parsed.warnings);
            if (parsed.extractedText) parsedTexts.push(parsed.extractedText);
          } else if (docEntry.validation.extension === 'csv') {
            const parsed = parseCsvBuffer(docEntry.sanitizedName, docEntry.buffer);
            warnings.push(...parsed.warnings);
            if (parsed.extractedText) parsedTexts.push(parsed.extractedText);
          } else if (docEntry.validation.extension === 'pdf') {
            const parsed = await parsePdfBuffer(docEntry.sanitizedName, docEntry.buffer);
            warnings.push(...parsed.warnings);
            if (parsed.isLikelyScannedPdf && parsed.rawPdfBuffer) {
              scannedPdfs.push({ fileName: docEntry.sanitizedName, buffer: parsed.rawPdfBuffer });
            } else if (parsed.extractedText) {
              parsedTexts.push(parsed.extractedText);
            }
          } else if (docEntry.validation.extension === 'txt') {
            const parsed = parseTxtBuffer(docEntry.sanitizedName, docEntry.buffer);
            if (parsed.extractedText) parsedTexts.push(parsed.extractedText);
          }
        }

        for (const imgEntry of zipResult.images) {
          await inspectImageMetadata(imgEntry.buffer);
          rawImages.push({
            fileName: imgEntry.sanitizedName,
            entryPath: imgEntry.entryPath,
            mimeType: imgEntry.validation.detectedMimeType as 'image/jpeg' | 'image/png' | 'image/webp',
            buffer: imgEntry.buffer,
          });
        }
      } else if (manifest.extension === 'xlsx') {
        const parsed = await parseXlsxBuffer(manifest.sanitizedName, buffer);
        warnings.push(...parsed.warnings);
        if (parsed.extractedText) parsedTexts.push(parsed.extractedText);
      } else if (manifest.extension === 'csv') {
        const parsed = parseCsvBuffer(manifest.sanitizedName, buffer);
        warnings.push(...parsed.warnings);
        if (parsed.extractedText) parsedTexts.push(parsed.extractedText);
      } else if (manifest.extension === 'pdf') {
        const parsed = await parsePdfBuffer(manifest.sanitizedName, buffer);
        warnings.push(...parsed.warnings);
        if (parsed.isLikelyScannedPdf && parsed.rawPdfBuffer) {
          scannedPdfs.push({ fileName: manifest.sanitizedName, buffer: parsed.rawPdfBuffer });
        } else if (parsed.extractedText) {
          parsedTexts.push(parsed.extractedText);
        }
      } else if (manifest.extension === 'txt') {
        const parsed = parseTxtBuffer(manifest.sanitizedName, buffer);
        if (parsed.extractedText) parsedTexts.push(parsed.extractedText);
      } else if (manifest.kind === 'image') {
        await inspectImageMetadata(buffer);
        rawImages.push({
          fileName: manifest.sanitizedName,
          entryPath: manifest.sanitizedName,
          mimeType: manifest.detectedMimeType as 'image/jpeg' | 'image/png' | 'image/webp',
          buffer,
        });
      }
    }

    // Store immutable original images cleanly
    const uploadedImageRefs: UploadedImageCandidate[] = [];
    for (const img of rawImages) {
      const imgId = crypto.randomUUID().slice(0, 10);
      const storagePath = `shops/${params.shopId}/imports/${jobId}/original-images/${imgId}/${img.fileName}`;
      let url = '';
      try {
        const saved = await saveBufferToStorage({
          storagePath,
          buffer: img.buffer,
          contentType: img.mimeType,
          customMetadata: {
            sellerUid: params.sellerUid,
            shopId: params.shopId,
            jobId,
          },
        });
        url = saved.downloadUrl;
      } catch (storageErr) {
        warnings.push(
          `Image URL fallback for ${img.fileName}: ${(storageErr as Error).message}`,
        );
      }
      uploadedImageRefs.push({
        fileName: img.fileName,
        entryPath: img.entryPath,
        storagePath,
        url,
      });
    }

    // Step 4: Batch extraction with Gemini
    const allCandidates: ExtractedProductCandidate[] = [];
    let totalTokens = 0;
    let totalCost = 0;

    const combinedText = parsedTexts.join('\n\n').trim();
    const batches = chunkTextIntoBatches(combinedText);
    const multimodalImgs: MultimodalImageInput[] = rawImages.slice(0, 12).map((r) => ({
      fileName: r.fileName,
      mimeType: r.mimeType,
      buffer: r.buffer,
    }));

    for (let i = 0; i < batches.length; i++) {
      const out = await extractProductsWithGemini({
        textPayload: batches[i],
        images: i === 0 ? multimodalImgs : [],
        categories,
        shopName: params.shopName,
        model: config.textModel,
      });
      allCandidates.push(...out.result.products);
      warnings.push(...out.result.warnings);
      totalTokens += out.tokensUsed;
      totalCost += out.estimatedCostUsd;
    }

    for (const pdfDoc of scannedPdfs) {
      const out = await extractProductsWithGemini({
        textPayload: `Extract every product item from PDF catalog: ${pdfDoc.fileName}`,
        pdfBuffer: pdfDoc.buffer,
        images: multimodalImgs,
        categories,
        shopName: params.shopName,
        model: config.textModel,
      });
      allCandidates.push(...out.result.products);
      warnings.push(...out.result.warnings);
      totalTokens += out.tokensUsed;
      totalCost += out.estimatedCostUsd;
    }

    // Pure image batch (seller uploaded product photos / handwritten list photos with no spreadsheet)
    if (batches.length === 0 && scannedPdfs.length === 0 && multimodalImgs.length > 0) {
      const out = await extractProductsWithGemini({
        textPayload:
          params.sellerNotes?.trim() ||
          'Extract product listing details from the uploaded product photos or rate card images.',
        images: multimodalImgs,
        categories,
        shopName: params.shopName,
        model: config.textModel,
      });
      allCandidates.push(...out.result.products);
      warnings.push(...out.result.warnings);
      totalTokens += out.tokensUsed;
      totalCost += out.estimatedCostUsd;
    }

    if (allCandidates.length === 0) {
      throw new Error('No product items could be extracted from the uploaded files.');
    }

    // Step 5: Link images, optionally enhance images, run duplicate detection, persist items
    let missingInfoCount = 0;
    let duplicateAlertCount = 0;
    let enhancementsDone = 0;
    const enhancedCacheByImgPath = new Map<
      string,
      { path: string; url: string; width: number; height: number; sizeBytes: number }
    >();

    const itemsCol = jobRef.collection('items');
    for (const candidate of allCandidates) {
      const itemRef = itemsCol.doc();
      const { matched, confidence: imgConfidence } = matchImageForCandidate(
        candidate,
        uploadedImageRefs,
      );
      const duplicates = detectDuplicatesForCandidate(candidate, existingProducts);

      const originalPaths = matched ? [matched.storagePath] : [];
      const originalUrls = matched && matched.url ? [matched.url] : [];

      let enhancedPath = '';
      let enhancedUrl = '';
      let enhancementStatus: 'none' | 'done' | 'failed' = 'none';
      let imageWidth = 0;
      let imageHeight = 0;
      let imageSizeBytes = 0;

      if (matched && params.enhanceImages) {
        const cachedEnh = enhancedCacheByImgPath.get(matched.storagePath);
        if (cachedEnh) {
          enhancedPath = cachedEnh.path;
          enhancedUrl = cachedEnh.url;
          imageWidth = cachedEnh.width;
          imageHeight = cachedEnh.height;
          imageSizeBytes = cachedEnh.sizeBytes;
          enhancementStatus = 'done';
        } else {
          const rawImg = rawImages.find((r) => r.fileName === matched.fileName);
          if (rawImg) {
            try {
              const enhResult = await enhanceProductImage({
                sourceBuffer: rawImg.buffer,
                sourceMimeType: rawImg.mimeType,
                useAiBackgroundRemoval:
                  Boolean(params.useAiBackgroundRemoval) &&
                  config.enableNanoBananaEnhance,
                whiteBackground: params.whiteBackground !== false,
                imageModel: config.imageModel,
              });
              warnings.push(...enhResult.warnings);
              const targetPath = `shops/${params.shopId}/imports/${jobId}/enhanced-images/${itemRef.id}/${enhResult.sha256.slice(0, 12)}.webp`;
              const saved = await saveBufferToStorage({
                storagePath: targetPath,
                buffer: enhResult.webpBuffer,
                contentType: 'image/webp',
                customMetadata: {
                  sellerUid: params.sellerUid,
                  shopId: params.shopId,
                  jobId,
                  itemId: itemRef.id,
                },
              });
              enhancedPath = saved.storagePath;
              enhancedUrl = saved.downloadUrl;
              imageWidth = enhResult.width;
              imageHeight = enhResult.height;
              imageSizeBytes = enhResult.sizeBytes;
              enhancementStatus = 'done';
              enhancementsDone++;
              enhancedCacheByImgPath.set(matched.storagePath, {
                path: enhancedPath,
                url: enhancedUrl,
                width: imageWidth,
                height: imageHeight,
                sizeBytes: imageSizeBytes,
              });
            } catch (enhErr) {
              enhancementStatus = 'failed';
              warnings.push(
                `Enhancement skipped for ${matched.fileName}: ${(enhErr as Error).message}`,
              );
            }
          }
        }
      }

      const missing = [...candidate.missingFields];
      if (originalPaths.length === 0 && !missing.includes('image')) {
        missing.push('image');
      }
      if (missing.length > 0) missingInfoCount++;
      if (duplicates.length > 0) duplicateAlertCount++;

      await itemRef.set({
        itemId: itemRef.id,
        jobId,
        sellerUid: params.sellerUid,
        shopId: params.shopId,
        status: 'DRAFT',
        name: candidate.name,
        nameHi: candidate.nameHi,
        brand: candidate.brand,
        categoryId: candidate.suggestedCategoryId,
        suggestedCategoryName: candidate.suggestedCategoryName,
        categoryConfidence: candidate.categoryConfidence,
        price: candidate.price,
        mrp: candidate.mrp,
        discountPercent:
          candidate.mrp && candidate.mrp > candidate.price && candidate.price > 0
            ? Math.min(
                95,
                Math.max(
                  1,
                  Math.round(
                    ((candidate.mrp - candidate.price) / candidate.mrp) * 100,
                  ),
                ),
              )
            : 0,
        quantity: candidate.quantity,
        unit: candidate.unit,
        availableStockCount: candidate.availableStockCount,
        stockStatus: candidate.stockStatus,
        description: candidate.description,
        comparisonKey: buildComparisonKey(
          candidate.brand,
          candidate.name,
          candidate.quantity,
          candidate.unit,
        ),
        originalImagePaths: originalPaths,
        originalImageUrls: originalUrls,
        enhancedImagePath: enhancedPath,
        enhancedImageUrl: enhancedUrl,
        selectedImageMode: enhancedUrl ? 'enhanced' : 'original',
        imageEnhancementStatus: enhancementStatus,
        imageMatchConfidence: imgConfidence,
        imageWidth,
        imageHeight,
        imageSizeBytes,
        aiExtraction: {
          rawTextSnippet: candidate.rawTextSnippet,
          confidence: candidate.confidence,
          model: config.textModel,
        },
        missingFields: missing,
        validationErrors: [],
        duplicateCandidates: duplicates,
        sellerConfirmed: false,
        adminApproved: false,
        adminNote: '',
        publishedProductId: '',
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }

    assertValidStateTransition({
      from: 'PROCESSING',
      to: 'DRAFT',
      actorRole: 'ai',
    });

    await jobRef.update({
      status: 'DRAFT',
      totalItems: allCandidates.length,
      draftCount: allCandidates.length,
      missingInfoCount,
      duplicateAlertCount,
      estimatedTokens: totalTokens,
      estimatedCostUsd: totalCost,
      errorMessage: '',
      updatedAt: FieldValue.serverTimestamp(),
    });

    await recordAiSpendActual({
      shopId: params.shopId,
      model: config.textModel,
      tokensUsed: totalTokens,
      actualCostUsd: totalCost,
      itemsProcessed: allCandidates.length,
      enhancementsDone,
    });

    await writeProductAuditLog({
      jobId,
      shopId: params.shopId,
      actorUid: params.sellerUid,
      actorRole: 'ai',
      action: 'ai_extracted',
      fromStatus: 'PROCESSING',
      toStatus: 'DRAFT',
      details: `Extracted ${allCandidates.length} draft item(s); ${missingInfoCount} missing-info alert(s); ${duplicateAlertCount} duplicate alert(s).`,
      model: config.textModel,
      tokensUsed: totalTokens,
      estimatedCostUsd: totalCost,
    });

    return {
      jobId,
      status: 'DRAFT',
      totalItems: allCandidates.length,
      warnings,
    };
  } catch (err) {
    assertValidStateTransition({
      from: 'PROCESSING',
      to: 'FAILED',
      actorRole: 'system',
    });
    const message = (err as Error).message.slice(0, 400);
    await jobRef.update({
      status: 'FAILED',
      errorMessage: message,
      updatedAt: FieldValue.serverTimestamp(),
    });
    await writeProductAuditLog({
      jobId,
      shopId: params.shopId,
      actorUid: params.sellerUid,
      actorRole: 'system',
      action: 'job_failed',
      fromStatus: 'PROCESSING',
      toStatus: 'FAILED',
      details: message,
    });
    throw new HttpsError('internal', message);
  }
}

export async function recomputeJobSummaryCounts(jobId: string): Promise<void> {
  const db = getDb();
  const jobRef = db.collection('product_import_jobs').doc(jobId);
  const itemsSnap = await jobRef.collection('items').get();

  let draftCount = 0;
  let confirmedCount = 0;
  let pendingReviewCount = 0;
  let approvedCount = 0;
  let publishedCount = 0;
  let rejectedCount = 0;
  let needsCorrectionCount = 0;
  let missingInfoCount = 0;
  let duplicateAlertCount = 0;

  for (const doc of itemsSnap.docs) {
    const d = doc.data();
    const st = String(d.status ?? 'DRAFT');
    if (st === 'DRAFT') draftCount++;
    else if (st === 'SELLER_CONFIRMED') confirmedCount++;
    else if (st === 'PENDING_ADMIN_REVIEW') pendingReviewCount++;
    else if (st === 'APPROVED') approvedCount++;
    else if (st === 'PUBLISHED') publishedCount++;
    else if (st === 'REJECTED') rejectedCount++;
    else if (st === 'NEEDS_CORRECTION') needsCorrectionCount++;

    if (Array.isArray(d.missingFields) && d.missingFields.length > 0) {
      missingInfoCount++;
    }
    if (Array.isArray(d.duplicateCandidates) && d.duplicateCandidates.length > 0) {
      duplicateAlertCount++;
    }
  }

  let jobStatus: ImportJobStatus = 'DRAFT';
  const total = itemsSnap.size;
  if (total > 0) {
    if (publishedCount === total) jobStatus = 'PUBLISHED';
    else if (approvedCount + publishedCount === total) jobStatus = 'APPROVED';
    else if (pendingReviewCount > 0) jobStatus = 'PENDING_ADMIN_REVIEW';
    else if (needsCorrectionCount > 0) jobStatus = 'NEEDS_CORRECTION';
    else if (rejectedCount === total) jobStatus = 'REJECTED';
    else if (confirmedCount === total) jobStatus = 'SELLER_CONFIRMED';
    else jobStatus = 'DRAFT';
  }

  await jobRef.update({
    status: jobStatus,
    totalItems: total,
    draftCount,
    confirmedCount,
    approvedCount,
    publishedCount,
    rejectedCount,
    needsCorrectionCount,
    missingInfoCount,
    duplicateAlertCount,
    updatedAt: FieldValue.serverTimestamp(),
  });
}

export async function confirmAndSubmitJobForReview(params: {
  jobId: string;
  sellerUid: string;
  shopId: string;
  itemIds?: string[];
}): Promise<{ submittedCount: number; rejectedItems: Array<{ itemId: string; errors: string[] }> }> {
  const db = getDb();
  const jobRef = db.collection('product_import_jobs').doc(params.jobId);
  const jobSnap = await jobRef.get();
  if (!jobSnap.exists) {
    throw new HttpsError('not-found', 'Import job not found.');
  }
  const jobData = jobSnap.data() ?? {};
  if (String(jobData.shopId ?? '') !== params.shopId) {
    throw new HttpsError('permission-denied', 'Import job belongs to another shop.');
  }

  const categories = await loadActiveCategories();
  const catSet = new Set(categories.map((c: ActiveCategoryRef) => c.categoryId));

  const itemsSnap = await jobRef.collection('items').get();
  const targetDocs = params.itemIds?.length
    ? itemsSnap.docs.filter((d) => params.itemIds!.includes(d.id))
    : itemsSnap.docs.filter((d) =>
        ['DRAFT', 'NEEDS_CORRECTION', 'SELLER_CONFIRMED'].includes(
          String(d.data().status ?? ''),
        ),
      );

  if (targetDocs.length === 0) {
    throw new HttpsError(
      'failed-precondition',
      'No draft items eligible for submission.',
    );
  }

  const rejectedItems: Array<{ itemId: string; errors: string[] }> = [];
  let submittedCount = 0;

  for (const doc of targetDocs) {
    const d = doc.data();
    const errors: string[] = [];
    const name = String(d.name ?? '').trim();
    const brand = String(d.brand ?? '').trim();
    const categoryId = String(d.categoryId ?? '').trim();
    const price = Number(d.price ?? 0);
    const mrp = d.mrp !== null && d.mrp !== undefined ? Number(d.mrp) : null;
    const quantity = Number(d.quantity ?? 0);
    const unit = String(d.unit ?? '');

    if (!name) errors.push('Product name is required.');
    if (!brand) errors.push('Brand name is required.');
    if (!categoryId || (catSet.size > 0 && !catSet.has(categoryId))) {
      errors.push('Valid category is required.');
    }
    if (!Number.isFinite(price) || price <= 0) {
      errors.push('Selling price must be greater than ₹0.');
    }
    if (mrp !== null && mrp < price) {
      errors.push('MRP cannot be lower than selling price.');
    }
    if (!Number.isFinite(quantity) || quantity <= 0) {
      errors.push('Pack quantity must be greater than 0.');
    }
    if (!(SUPPORTED_UNITS as readonly string[]).includes(unit)) {
      errors.push(`Unsupported unit "${unit}".`);
    }

    if (errors.length > 0) {
      rejectedItems.push({ itemId: doc.id, errors });
      await doc.ref.update({
        validationErrors: errors,
        updatedAt: FieldValue.serverTimestamp(),
      });
      continue;
    }

    const prevStatus = String(d.status ?? 'DRAFT') as ImportJobStatus;
    if (prevStatus !== 'SELLER_CONFIRMED') {
      assertValidStateTransition({
        from: prevStatus,
        to: 'SELLER_CONFIRMED',
        actorRole: 'seller',
      });
    }
    assertValidStateTransition({
      from: 'SELLER_CONFIRMED',
      to: 'PENDING_ADMIN_REVIEW',
      actorRole: 'system',
    });

    await doc.ref.update({
      status: 'PENDING_ADMIN_REVIEW',
      sellerConfirmed: true,
      validationErrors: [],
      confirmedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    submittedCount++;
  }

  await recomputeJobSummaryCounts(params.jobId);

  if (submittedCount > 0) {
    const notifRef = db.collection('notifications').doc();
    await notifRef.set({
      notificationId: notifRef.id,
      recipientRole: 'admin',
      shopId: params.shopId,
      title: 'AI Product Import Ready for Review',
      body: `${submittedCount} seller-confirmed item(s) awaiting Admin approval.`,
      type: 'approval',
      relatedId: params.jobId,
      isRead: false,
      createdAt: FieldValue.serverTimestamp(),
    });

    await writeProductAuditLog({
      jobId: params.jobId,
      shopId: params.shopId,
      actorUid: params.sellerUid,
      actorRole: 'seller',
      action: 'submitted_for_review',
      fromStatus: 'SELLER_CONFIRMED',
      toStatus: 'PENDING_ADMIN_REVIEW',
      details: `Seller confirmed and submitted ${submittedCount} item(s) for Admin review.`,
    });
  }

  return { submittedCount, rejectedItems };
}

export async function adminModerateAndPublishItems(params: {
  jobId: string;
  adminUid: string;
  action: 'approve_and_publish' | 'approve_only' | 'reject' | 'request_corrections';
  itemIds: string[];
  note?: string;
}): Promise<{ processedCount: number; publishedProductIds: string[] }> {
  const db = getDb();
  const jobRef = db.collection('product_import_jobs').doc(params.jobId);
  const jobSnap = await jobRef.get();
  if (!jobSnap.exists) {
    throw new HttpsError('not-found', 'Import job not found.');
  }
  const jobData = jobSnap.data() ?? {};
  const shopId = String(jobData.shopId ?? '');

  const shopSnap = await db.collection('shops').doc(shopId).get();
  const shopData = shopSnap.data();
  const shopPublic =
    Boolean(shopData) &&
    shopData?.isApproved === true &&
    shopData?.isActive === true;

  const publishedProductIds: string[] = [];
  let processedCount = 0;

  for (const itemId of params.itemIds) {
    const itemRef = jobRef.collection('items').doc(itemId);
    await db.runTransaction(async (tx) => {
      const itemSnap = await tx.get(itemRef);
      if (!itemSnap.exists) {
        throw new HttpsError('not-found', `Import item ${itemId} not found.`);
      }
      const d = itemSnap.data()!;
      const curStatus = String(d.status) as ImportJobStatus;

      if (params.action === 'reject') {
        assertValidStateTransition({
          from: curStatus,
          to: 'REJECTED',
          actorRole: 'admin',
        });
        tx.update(itemRef, {
          status: 'REJECTED',
          adminApproved: false,
          adminNote: (params.note ?? '').trim().slice(0, 300),
          updatedAt: FieldValue.serverTimestamp(),
        });
        processedCount++;
        return;
      }

      if (params.action === 'request_corrections') {
        assertValidStateTransition({
          from: curStatus,
          to: 'NEEDS_CORRECTION',
          actorRole: 'admin',
        });
        tx.update(itemRef, {
          status: 'NEEDS_CORRECTION',
          sellerConfirmed: false,
          adminApproved: false,
          adminNote: (params.note ?? '').trim().slice(0, 300),
          updatedAt: FieldValue.serverTimestamp(),
        });
        processedCount++;
        return;
      }

      // Admin approval path
      if (curStatus !== 'APPROVED') {
        assertValidStateTransition({
          from: curStatus,
          to: 'APPROVED',
          actorRole: 'admin',
        });
      }

      if (params.action === 'approve_only') {
        tx.update(itemRef, {
          status: 'APPROVED',
          adminApproved: true,
          adminNote: (params.note ?? '').trim().slice(0, 300),
          approvedAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        });
        processedCount++;
        return;
      }

      // Atomic trusted-backend publishing (APPROVED -> PUBLISHED)
      assertValidStateTransition({
        from: 'APPROVED',
        to: 'PUBLISHED',
        actorRole: 'system',
      });

      const existingProdId = String(d.publishedProductId ?? '').trim();
      const prodRef = existingProdId
        ? db.collection('products').doc(existingProdId)
        : db.collection('products').doc();

      const originalUrls = Array.isArray(d.originalImageUrls)
        ? (d.originalImageUrls as string[])
        : [];
      const originalUrl = originalUrls[0] ?? '';
      const enhancedUrl = String(d.enhancedImageUrl ?? '');
      const selectedMode = String(d.selectedImageMode ?? 'enhanced');
      const primaryImage =
        selectedMode === 'original'
          ? (originalUrl || enhancedUrl)
          : (enhancedUrl || originalUrl);

      const price = Number(d.price ?? 0);
      const mrp =
        d.mrp !== null && d.mrp !== undefined && Number(d.mrp) >= price
          ? Number(d.mrp)
          : price;
      const discountPercent =
        mrp > price && mrp > 0
          ? Math.min(95, Math.max(1, Math.round(((mrp - price) / mrp) * 100)))
          : 0;

      tx.set(
        prodRef,
        {
          productId: prodRef.id,
          shopId,
          name: String(d.name ?? ''),
          nameHi: String(d.nameHi ?? ''),
          brand: String(d.brand ?? 'Local'),
          categoryId: String(d.categoryId ?? 'cat-grocery'),
          price,
          mrp,
          discountPercent,
          quantity: Number(d.quantity ?? 1),
          unit: String(d.unit ?? 'pcs'),
          availableStockCount: Number(d.availableStockCount ?? 10),
          stockStatus: String(d.stockStatus ?? 'in_stock'),
          imageUrl: primaryImage,
          imageUrls:
            originalUrl && enhancedUrl && primaryImage !== originalUrl
              ? [originalUrl]
              : [],
          originalImageUrl: originalUrl,
          enhancedImageUrl: enhancedUrl,
          aiSourceJobId: params.jobId,
          aiSourceItemId: itemId,
          description: String(d.description ?? ''),
          comparisonKey:
            String(d.comparisonKey ?? '') ||
            buildComparisonKey(
              String(d.brand ?? ''),
              String(d.name ?? ''),
              Number(d.quantity ?? 1),
              String(d.unit ?? 'pcs'),
            ),
          isActive: true,
          isModeratedBlocked: false,
          shopPublic,
          approvalStatus: 'approved',
          approvalNote: (params.note ?? '').trim().slice(0, 300),
          isFeatured: false,
          orderCount: 0,
          createdAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );

      tx.update(itemRef, {
        status: 'PUBLISHED',
        adminApproved: true,
        adminNote: (params.note ?? '').trim().slice(0, 300),
        publishedProductId: prodRef.id,
        approvedAt: FieldValue.serverTimestamp(),
        publishedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });

      publishedProductIds.push(prodRef.id);
      processedCount++;
    });
  }

  await recomputeJobSummaryCounts(params.jobId);

  await writeProductAuditLog({
    jobId: params.jobId,
    shopId,
    actorUid: params.adminUid,
    actorRole: 'admin',
    action: `admin_${params.action}`,
    fromStatus: 'PENDING_ADMIN_REVIEW',
    toStatus:
      params.action === 'approve_and_publish'
        ? 'PUBLISHED'
        : params.action === 'approve_only'
          ? 'APPROVED'
          : params.action === 'reject'
            ? 'REJECTED'
            : 'NEEDS_CORRECTION',
    details: `Admin processed ${processedCount} item(s) with action "${params.action}".${params.note ? ` Note: ${params.note}` : ''}`,
  });

  // Notify seller of review result
  const sellerUid = String(jobData.sellerUid ?? '');
  if (sellerUid && processedCount > 0) {
    const notifRef = db.collection('notifications').doc();
    await notifRef.set({
      notificationId: notifRef.id,
      recipientUid: sellerUid,
      recipientRole: 'seller',
      shopId,
      title:
        params.action === 'approve_and_publish'
          ? 'AI Products Published Live'
          : 'AI Import Review Update',
      body:
        params.action === 'approve_and_publish'
          ? `${processedCount} product(s) approved & published to Naurangia Bazaar.`
          : `${processedCount} product(s) updated: ${params.action}${params.note ? ` (${params.note})` : ''}`,
      type: 'approval',
      relatedId: params.jobId,
      isRead: false,
      createdAt: FieldValue.serverTimestamp(),
    });
  }

  return { processedCount, publishedProductIds };
}
