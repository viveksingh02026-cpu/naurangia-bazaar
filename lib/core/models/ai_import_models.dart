import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/stock_status.dart';

enum ImportJobStatus {
  uploaded('UPLOADED'),
  processing('PROCESSING'),
  draft('DRAFT'),
  sellerConfirmed('SELLER_CONFIRMED'),
  pendingAdminReview('PENDING_ADMIN_REVIEW'),
  approved('APPROVED'),
  published('PUBLISHED'),
  needsCorrection('NEEDS_CORRECTION'),
  rejected('REJECTED'),
  failed('FAILED'),
  archived('ARCHIVED');

  const ImportJobStatus(this.value);
  final String value;

  static ImportJobStatus tryParse(Object? raw) {
    final s = (raw as String? ?? '').trim().toUpperCase();
    for (final v in ImportJobStatus.values) {
      if (v.value == s) return v;
    }
    return ImportJobStatus.draft;
  }

  String localizedLabel(String languageCode) {
    final hi = languageCode == 'hi';
    return switch (this) {
      ImportJobStatus.uploaded => hi ? 'अपलोड हो गया' : 'Uploaded',
      ImportJobStatus.processing => hi ? 'AI प्रोसेसिंग' : 'AI Processing',
      ImportJobStatus.draft => hi ? 'ड्राफ़्ट' : 'Draft',
      ImportJobStatus.sellerConfirmed =>
        hi ? 'विक्रेता द्वारा पुष्ट' : 'Seller Confirmed',
      ImportJobStatus.pendingAdminReview =>
        hi ? 'एडमिन समीक्षा लंबित' : 'Pending Admin Review',
      ImportJobStatus.approved => hi ? 'स्वीकृत' : 'Approved',
      ImportJobStatus.published => hi ? 'प्रकाशित' : 'Published',
      ImportJobStatus.needsCorrection =>
        hi ? 'सुधार आवश्यक' : 'Needs Correction',
      ImportJobStatus.rejected => hi ? 'अस्वीकृत' : 'Rejected',
      ImportJobStatus.failed => hi ? 'विफल' : 'Failed',
      ImportJobStatus.archived => hi ? 'संग्रहीत' : 'Archived',
    };
  }
}

class AiUploadFileInput {
  const AiUploadFileInput({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;
}

class UploadedImportFileManifest {
  const UploadedImportFileManifest({
    required this.fileId,
    required this.originalName,
    required this.sanitizedName,
    required this.detectedMimeType,
    required this.extension,
    required this.sizeBytes,
    required this.storagePath,
    required this.kind,
  });

  final String fileId;
  final String originalName;
  final String sanitizedName;
  final String detectedMimeType;
  final String extension;
  final int sizeBytes;
  final String storagePath;
  final String kind;

  factory UploadedImportFileManifest.fromMap(Map<String, dynamic> map) {
    return UploadedImportFileManifest(
      fileId: (map['fileId'] as String? ?? '').trim(),
      originalName: (map['originalName'] as String? ?? '').trim(),
      sanitizedName: (map['sanitizedName'] as String? ?? '').trim(),
      detectedMimeType: (map['detectedMimeType'] as String? ?? '').trim(),
      extension: (map['extension'] as String? ?? '').trim(),
      sizeBytes: parseInt(map['sizeBytes']),
      storagePath: (map['storagePath'] as String? ?? '').trim(),
      kind: (map['kind'] as String? ?? 'document').trim(),
    );
  }
}

class DuplicateCandidateAlert {
  const DuplicateCandidateAlert({
    required this.productId,
    required this.shopProductName,
    required this.brand,
    required this.price,
    required this.similarityScore,
    required this.matchReason,
  });

  final String productId;
  final String shopProductName;
  final String brand;
  final double price;
  final double similarityScore;
  final String matchReason;

  factory DuplicateCandidateAlert.fromMap(Map<String, dynamic> map) {
    return DuplicateCandidateAlert(
      productId: (map['productId'] as String? ?? '').trim(),
      shopProductName: (map['shopProductName'] as String? ?? '').trim(),
      brand: (map['brand'] as String? ?? '').trim(),
      price: parseDouble(map['price']),
      similarityScore: parseDouble(map['similarityScore']),
      matchReason: (map['matchReason'] as String? ?? '').trim(),
    );
  }
}

class ProductImportJob {
  const ProductImportJob({
    required this.jobId,
    required this.sellerUid,
    required this.shopId,
    required this.status,
    required this.sourceType,
    required this.files,
    required this.totalItems,
    required this.draftCount,
    required this.confirmedCount,
    required this.approvedCount,
    required this.publishedCount,
    required this.rejectedCount,
    required this.needsCorrectionCount,
    required this.missingInfoCount,
    required this.duplicateAlertCount,
    required this.retryCount,
    required this.maxRetries,
    required this.errorMessage,
    required this.aiModelUsed,
    required this.estimatedTokens,
    required this.estimatedCostUsd,
    required this.sellerNotes,
    required this.adminReviewNote,
    this.createdAt,
    this.updatedAt,
  });

  final String jobId;
  final String sellerUid;
  final String shopId;
  final ImportJobStatus status;
  final String sourceType;
  final List<UploadedImportFileManifest> files;
  final int totalItems;
  final int draftCount;
  final int confirmedCount;
  final int approvedCount;
  final int publishedCount;
  final int rejectedCount;
  final int needsCorrectionCount;
  final int missingInfoCount;
  final int duplicateAlertCount;
  final int retryCount;
  final int maxRetries;
  final String errorMessage;
  final String aiModelUsed;
  final int estimatedTokens;
  final double estimatedCostUsd;
  final String sellerNotes;
  final String adminReviewNote;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get canRetry =>
      status == ImportJobStatus.failed && retryCount < maxRetries;

  factory ProductImportJob.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final rawFiles = (map['files'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((e) =>
            UploadedImportFileManifest.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    return ProductImportJob(
      jobId: (map['jobId'] as String?)?.trim().isNotEmpty == true
          ? (map['jobId'] as String).trim()
          : (documentId ?? ''),
      sellerUid: (map['sellerUid'] as String? ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      status: ImportJobStatus.tryParse(map['status']),
      sourceType: (map['sourceType'] as String? ?? 'mixed').trim(),
      files: rawFiles,
      totalItems: parseInt(map['totalItems']),
      draftCount: parseInt(map['draftCount']),
      confirmedCount: parseInt(map['confirmedCount']),
      approvedCount: parseInt(map['approvedCount']),
      publishedCount: parseInt(map['publishedCount']),
      rejectedCount: parseInt(map['rejectedCount']),
      needsCorrectionCount: parseInt(map['needsCorrectionCount']),
      missingInfoCount: parseInt(map['missingInfoCount']),
      duplicateAlertCount: parseInt(map['duplicateAlertCount']),
      retryCount: parseInt(map['retryCount']),
      maxRetries: parseInt(map['maxRetries'], fallback: 3),
      errorMessage: (map['errorMessage'] as String? ?? '').trim(),
      aiModelUsed: (map['aiModelUsed'] as String? ?? '').trim(),
      estimatedTokens: parseInt(map['estimatedTokens']),
      estimatedCostUsd: parseDouble(map['estimatedCostUsd']),
      sellerNotes: (map['sellerNotes'] as String? ?? '').trim(),
      adminReviewNote: (map['adminReviewNote'] as String? ?? '').trim(),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory ProductImportJob.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ProductImportJob.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }
}

class ProductImportItem {
  const ProductImportItem({
    required this.itemId,
    required this.jobId,
    required this.sellerUid,
    required this.shopId,
    required this.status,
    required this.name,
    required this.nameHi,
    required this.brand,
    required this.categoryId,
    required this.suggestedCategoryName,
    required this.categoryConfidence,
    required this.price,
    this.mrp,
    required this.discountPercent,
    required this.quantity,
    required this.unit,
    required this.availableStockCount,
    required this.stockStatus,
    required this.description,
    required this.comparisonKey,
    required this.originalImagePaths,
    required this.originalImageUrls,
    required this.enhancedImagePath,
    required this.enhancedImageUrl,
    required this.selectedImageMode,
    required this.imageEnhancementStatus,
    required this.imageMatchConfidence,
    required this.imageWidth,
    required this.imageHeight,
    required this.imageSizeBytes,
    required this.missingFields,
    required this.validationErrors,
    required this.duplicateCandidates,
    required this.sellerConfirmed,
    required this.adminApproved,
    required this.adminNote,
    required this.publishedProductId,
    this.createdAt,
    this.updatedAt,
  });

  final String itemId;
  final String jobId;
  final String sellerUid;
  final String shopId;
  final ImportJobStatus status;
  final String name;
  final String nameHi;
  final String brand;
  final String categoryId;
  final String suggestedCategoryName;
  final double categoryConfidence;
  final double price;
  final double? mrp;
  final int discountPercent;
  final double quantity;
  final String unit;
  final int availableStockCount;
  final StockStatus stockStatus;
  final String description;
  final String comparisonKey;
  final List<String> originalImagePaths;
  final List<String> originalImageUrls;
  final String enhancedImagePath;
  final String enhancedImageUrl;
  final String selectedImageMode; // 'original' | 'enhanced'
  final String imageEnhancementStatus; // 'none' | 'done' | 'failed'
  final double imageMatchConfidence;
  final int imageWidth;
  final int imageHeight;
  final int imageSizeBytes;
  final List<String> missingFields;
  final List<String> validationErrors;
  final List<DuplicateCandidateAlert> duplicateCandidates;
  final bool sellerConfirmed;
  final bool adminApproved;
  final String adminNote;
  final String publishedProductId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get displayImageUrl {
    final orig = originalImageUrls.isNotEmpty ? originalImageUrls.first : '';
    if (selectedImageMode == 'original') {
      return orig.isNotEmpty ? orig : enhancedImageUrl;
    }
    return enhancedImageUrl.isNotEmpty ? enhancedImageUrl : orig;
  }

  bool get canSellerEdit =>
      status == ImportJobStatus.draft ||
      status == ImportJobStatus.needsCorrection ||
      status == ImportJobStatus.sellerConfirmed;

  factory ProductImportItem.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final origPaths = (map['originalImagePaths'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    final origUrls = (map['originalImageUrls'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    final missing = (map['missingFields'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    final valErrs = (map['validationErrors'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    final dups = (map['duplicateCandidates'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (m) => DuplicateCandidateAlert.fromMap(Map<String, dynamic>.from(m)),
        )
        .toList();

    return ProductImportItem(
      itemId: (map['itemId'] as String?)?.trim().isNotEmpty == true
          ? (map['itemId'] as String).trim()
          : (documentId ?? ''),
      jobId: (map['jobId'] as String? ?? '').trim(),
      sellerUid: (map['sellerUid'] as String? ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      status: ImportJobStatus.tryParse(map['status']),
      name: (map['name'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      brand: (map['brand'] as String? ?? 'Local').trim(),
      categoryId: (map['categoryId'] as String? ?? '').trim(),
      suggestedCategoryName:
          (map['suggestedCategoryName'] as String? ?? '').trim(),
      categoryConfidence: parseDouble(map['categoryConfidence'], fallback: 0.5),
      price: parseDouble(map['price']),
      mrp: map['mrp'] != null ? parseDouble(map['mrp']) : null,
      discountPercent: parseInt(map['discountPercent']),
      quantity: parseDouble(map['quantity'], fallback: 1),
      unit: (map['unit'] as String? ?? 'pcs').trim(),
      availableStockCount: parseInt(map['availableStockCount'], fallback: 10),
      stockStatus: StockStatus.fromString(map['stockStatus']),
      description: (map['description'] as String? ?? '').trim(),
      comparisonKey: (map['comparisonKey'] as String? ?? '').trim(),
      originalImagePaths: origPaths,
      originalImageUrls: origUrls,
      enhancedImagePath: (map['enhancedImagePath'] as String? ?? '').trim(),
      enhancedImageUrl: (map['enhancedImageUrl'] as String? ?? '').trim(),
      selectedImageMode:
          (map['selectedImageMode'] as String? ?? 'enhanced').trim(),
      imageEnhancementStatus:
          (map['imageEnhancementStatus'] as String? ?? 'none').trim(),
      imageMatchConfidence: parseDouble(map['imageMatchConfidence']),
      imageWidth: parseInt(map['imageWidth']),
      imageHeight: parseInt(map['imageHeight']),
      imageSizeBytes: parseInt(map['imageSizeBytes']),
      missingFields: missing,
      validationErrors: valErrs,
      duplicateCandidates: dups,
      sellerConfirmed: parseBool(map['sellerConfirmed']),
      adminApproved: parseBool(map['adminApproved']),
      adminNote: (map['adminNote'] as String? ?? '').trim(),
      publishedProductId: (map['publishedProductId'] as String? ?? '').trim(),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory ProductImportItem.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ProductImportItem.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  ProductImportItem copyWith({
    ImportJobStatus? status,
    String? name,
    String? nameHi,
    String? brand,
    String? categoryId,
    double? price,
    double? mrp,
    bool clearMrp = false,
    int? discountPercent,
    double? quantity,
    String? unit,
    int? availableStockCount,
    StockStatus? stockStatus,
    String? description,
    String? comparisonKey,
    String? selectedImageMode,
    List<String>? missingFields,
    bool? sellerConfirmed,
  }) {
    return ProductImportItem(
      itemId: itemId,
      jobId: jobId,
      sellerUid: sellerUid,
      shopId: shopId,
      status: status ?? this.status,
      name: name ?? this.name,
      nameHi: nameHi ?? this.nameHi,
      brand: brand ?? this.brand,
      categoryId: categoryId ?? this.categoryId,
      suggestedCategoryName: suggestedCategoryName,
      categoryConfidence: categoryConfidence,
      price: price ?? this.price,
      mrp: clearMrp ? null : (mrp ?? this.mrp),
      discountPercent: discountPercent ?? this.discountPercent,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      availableStockCount: availableStockCount ?? this.availableStockCount,
      stockStatus: stockStatus ?? this.stockStatus,
      description: description ?? this.description,
      comparisonKey: comparisonKey ?? this.comparisonKey,
      originalImagePaths: originalImagePaths,
      originalImageUrls: originalImageUrls,
      enhancedImagePath: enhancedImagePath,
      enhancedImageUrl: enhancedImageUrl,
      selectedImageMode: selectedImageMode ?? this.selectedImageMode,
      imageEnhancementStatus: imageEnhancementStatus,
      imageMatchConfidence: imageMatchConfidence,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      imageSizeBytes: imageSizeBytes,
      missingFields: missingFields ?? this.missingFields,
      validationErrors: validationErrors,
      duplicateCandidates: duplicateCandidates,
      sellerConfirmed: sellerConfirmed ?? this.sellerConfirmed,
      adminApproved: adminApproved,
      adminNote: adminNote,
      publishedProductId: publishedProductId,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class ProductAuditLogEntry {
  const ProductAuditLogEntry({
    required this.logId,
    required this.jobId,
    this.itemId,
    this.productId,
    required this.shopId,
    required this.actorUid,
    required this.actorRole,
    required this.action,
    required this.fromStatus,
    required this.toStatus,
    required this.details,
    this.model,
    this.tokensUsed,
    this.estimatedCostUsd,
    this.timestamp,
  });

  final String logId;
  final String jobId;
  final String? itemId;
  final String? productId;
  final String shopId;
  final String actorUid;
  final String actorRole;
  final String action;
  final String fromStatus;
  final String toStatus;
  final String details;
  final String? model;
  final int? tokensUsed;
  final double? estimatedCostUsd;
  final DateTime? timestamp;

  factory ProductAuditLogEntry.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    return ProductAuditLogEntry(
      logId: (map['logId'] as String?)?.trim().isNotEmpty == true
          ? (map['logId'] as String).trim()
          : (documentId ?? ''),
      jobId: (map['jobId'] as String? ?? '').trim(),
      itemId: (map['itemId'] as String?)?.trim(),
      productId: (map['productId'] as String?)?.trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      actorUid: (map['actorUid'] as String? ?? '').trim(),
      actorRole: (map['actorRole'] as String? ?? 'system').trim(),
      action: (map['action'] as String? ?? '').trim(),
      fromStatus: (map['fromStatus'] as String? ?? '').trim(),
      toStatus: (map['toStatus'] as String? ?? '').trim(),
      details: (map['details'] as String? ?? '').trim(),
      model: (map['model'] as String?)?.trim(),
      tokensUsed:
          map['tokensUsed'] != null ? parseInt(map['tokensUsed']) : null,
      estimatedCostUsd: map['estimatedCostUsd'] != null
          ? parseDouble(map['estimatedCostUsd'])
          : null,
      timestamp: parseFirestoreDate(map['timestamp']),
    );
  }

  factory ProductAuditLogEntry.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ProductAuditLogEntry.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }
}

class AiRuntimeConfigModel {
  const AiRuntimeConfigModel({
    this.enabled = true,
    this.monthlyBudgetUsd = 10.0,
    this.maxSellerDailyJobs = 10,
    this.maxSellerDailyAiItems = 150,
    this.maxSellerDailyEnhancements = 40,
    this.enableNanoBananaEnhance = true,
    this.textModel = 'gemini-helium',
    this.imageModel = 'gemini-nano-banana-3',
  });

  final bool enabled;
  final double monthlyBudgetUsd;
  final int maxSellerDailyJobs;
  final int maxSellerDailyAiItems;
  final int maxSellerDailyEnhancements;
  final bool enableNanoBananaEnhance;
  final String textModel;
  final String imageModel;

  factory AiRuntimeConfigModel.fromMap(Map<String, dynamic> map) {
    return AiRuntimeConfigModel(
      enabled: parseBool(map['enabled'], fallback: true),
      monthlyBudgetUsd: parseDouble(map['monthlyBudgetUsd'], fallback: 10.0),
      maxSellerDailyJobs: parseInt(map['maxSellerDailyJobs'], fallback: 10),
      maxSellerDailyAiItems:
          parseInt(map['maxSellerDailyAiItems'], fallback: 150),
      maxSellerDailyEnhancements:
          parseInt(map['maxSellerDailyEnhancements'], fallback: 40),
      enableNanoBananaEnhance:
          parseBool(map['enableNanoBananaEnhance'], fallback: true),
      textModel: (map['textModel'] as String? ?? 'gemini-helium').trim(),
      imageModel:
          (map['imageModel'] as String? ?? 'gemini-nano-banana-3').trim(),
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'enabled': enabled,
      'monthlyBudgetUsd': monthlyBudgetUsd,
      'maxSellerDailyJobs': maxSellerDailyJobs,
      'maxSellerDailyAiItems': maxSellerDailyAiItems,
      'maxSellerDailyEnhancements': maxSellerDailyEnhancements,
      'enableNanoBananaEnhance': enableNanoBananaEnhance,
      'textModel': textModel,
      'imageModel': imageModel,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class AiUsageQuotaModel {
  const AiUsageQuotaModel({
    required this.shopId,
    required this.dayKey,
    required this.jobsToday,
    required this.aiItemsToday,
    required this.enhancementsToday,
    required this.tokensUsedAllTime,
    required this.estimatedCostUsdAllTime,
  });

  final String shopId;
  final String dayKey;
  final int jobsToday;
  final int aiItemsToday;
  final int enhancementsToday;
  final int tokensUsedAllTime;
  final double estimatedCostUsdAllTime;

  factory AiUsageQuotaModel.fromMap(Map<String, dynamic> map) {
    return AiUsageQuotaModel(
      shopId: (map['shopId'] as String? ?? '').trim(),
      dayKey: (map['dayKey'] as String? ?? '').trim(),
      jobsToday: parseInt(map['jobsToday']),
      aiItemsToday: parseInt(map['aiItemsToday']),
      enhancementsToday: parseInt(map['enhancementsToday']),
      tokensUsedAllTime: parseInt(map['tokensUsedAllTime']),
      estimatedCostUsdAllTime: parseDouble(map['estimatedCostUsdAllTime']),
    );
  }
}

class AiMonthlyUsageModel {
  const AiMonthlyUsageModel({
    required this.monthKey,
    required this.totalJobs,
    required this.totalTokens,
    required this.totalCostUsd,
    required this.totalEnhancements,
    required this.lastModelUsed,
  });

  final String monthKey;
  final int totalJobs;
  final int totalTokens;
  final double totalCostUsd;
  final int totalEnhancements;
  final String lastModelUsed;

  factory AiMonthlyUsageModel.fromMap(Map<String, dynamic> map) {
    return AiMonthlyUsageModel(
      monthKey: (map['monthKey'] as String? ?? '').trim(),
      totalJobs: parseInt(map['totalJobs']),
      totalTokens: parseInt(map['totalTokens']),
      totalCostUsd: parseDouble(map['totalCostUsd']),
      totalEnhancements: parseInt(map['totalEnhancements']),
      lastModelUsed: (map['lastModelUsed'] as String? ?? '').trim(),
    );
  }
}

class SellerAiChatTurnResult {
  const SellerAiChatTurnResult({
    required this.replyEn,
    required this.replyHi,
    this.createdJobId,
    this.extractedCount = 0,
    this.suggestedNames = const <String>[],
  });

  final String replyEn;
  final String replyHi;
  final String? createdJobId;
  final int extractedCount;
  final List<String> suggestedNames;
}
