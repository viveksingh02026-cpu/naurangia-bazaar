import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:naurangia_bazaar/core/config/ai_backend_config.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/models.dart';

class AiAssistantException implements Exception {
  const AiAssistantException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

abstract class AiListingRepository {
  Stream<List<ProductImportJob>> watchShopImportJobs(
    String shopId, {
    int limit = 25,
  });

  Stream<List<ProductImportJob>> watchAllImportJobs({int limit = 50});

  Stream<List<ProductImportItem>> watchJobItems(
    String jobId, {
    int limit = 150,
  });

  Stream<List<ProductImportItem>> watchAdminReviewQueue({int limit = 120});

  Stream<List<ProductAuditLogEntry>> watchProductAuditLogs({
    String? shopId,
    String? jobId,
    int limit = 60,
  });

  Stream<AiUsageQuotaModel?> watchShopQuota(String shopId);
  Stream<AiRuntimeConfigModel> watchAiConfig();
  Stream<List<AiMonthlyUsageModel>> watchMonthlyUsage({int limit = 6});

  Future<({String jobId, int totalItems, List<String> warnings})>
      createAndProcessImportJob({
    required String shopId,
    required List<AiUploadFileInput> files,
    String sellerNotes = '',
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
    void Function(double progress)? onProgress,
  });

  Future<({String jobId, int totalItems, List<String> warnings})>
      retryFailedImportJob({
    required String jobId,
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  });

  Future<({String enhancedImageUrl, bool usedAiBgRemoval, List<String> warnings})>
      enhanceImportItemImage({
    required String jobId,
    required String itemId,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  });

  Future<SellerAiChatTurnResult> sendSellerAiChat({
    required String message,
    bool createDraftJob = false,
    List<AiUploadFileInput> images = const <AiUploadFileInput>[],
  });

  Future<void> updateDraftItem({
    required String sellerUid,
    required ProductImportItem item,
    required ProductImportItem previous,
  });

  Future<void> archiveImportJob({
    required String sellerUid,
    required ProductImportJob job,
  });

  Future<({int submittedCount, List<String> rejectedSummaries})>
      submitJobForReview({
    required String jobId,
    List<String>? itemIds,
  });

  Future<({int processedCount, List<String> publishedProductIds})>
      adminReviewItems({
    required String jobId,
    required String action,
    required List<String> itemIds,
    String note = '',
  });

  Future<({int processedCount, List<String> publishedProductIds})>
      publishApprovedItems({
    required String jobId,
    List<String>? itemIds,
  });

  Future<void> saveAiConfig(AiRuntimeConfigModel config);
}

class FirebaseAiListingRepository implements AiListingRepository {
  FirebaseAiListingRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseStorage? storage,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _functions = functions ?? AiBackendConfig.getFunctions(),
        _storage = storage ?? AiBackendConfig.getStorage(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _jobs =>
      _firestore.collection('product_import_jobs');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('product_audit_logs');

  AiAssistantException _mapFunctionError(Object err) {
    if (err is AiAssistantException) return err;
    if (err is FirebaseFunctionsException) {
      if (err.code == 'not-found' ||
          err.code == 'unavailable' ||
          err.code == 'unimplemented') {
        return const AiAssistantException(
          'backend-unavailable',
          'AI backend Cloud Functions are not reachable right now. Ensure Firebase Blaze billing + Cloud Functions are deployed or start Firebase Emulators (--dart-define=USE_FIREBASE_EMULATORS=true).',
        );
      }
      return AiAssistantException(
        err.code,
        err.message ?? 'AI processing error (${err.code}).',
      );
    }
    return AiAssistantException('unknown', err.toString());
  }

  @override
  Stream<List<ProductImportJob>> watchShopImportJobs(
    String shopId, {
    int limit = 25,
  }) {
    return _jobs
        .where('shopId', isEqualTo: shopId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(ProductImportJob.fromDocument).toList());
  }

  @override
  Stream<List<ProductImportJob>> watchAllImportJobs({int limit = 50}) {
    return _jobs
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(ProductImportJob.fromDocument).toList());
  }

  @override
  Stream<List<ProductImportItem>> watchJobItems(
    String jobId, {
    int limit = 150,
  }) {
    return _jobs
        .doc(jobId)
        .collection('items')
        .orderBy('createdAt', descending: false)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(ProductImportItem.fromDocument).toList());
  }

  @override
  Stream<List<ProductImportItem>> watchAdminReviewQueue({int limit = 120}) {
    return _firestore
        .collectionGroup('items')
        .where('status', isEqualTo: 'PENDING_ADMIN_REVIEW')
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(ProductImportItem.fromDocument).toList());
  }

  @override
  Stream<List<ProductAuditLogEntry>> watchProductAuditLogs({
    String? shopId,
    String? jobId,
    int limit = 60,
  }) {
    Query<Map<String, dynamic>> query = _logs;
    if (jobId != null && jobId.isNotEmpty) {
      query = query.where('jobId', isEqualTo: jobId);
    } else if (shopId != null && shopId.isNotEmpty) {
      query = query.where('shopId', isEqualTo: shopId);
    }
    return query
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(ProductAuditLogEntry.fromDocument).toList());
  }

  @override
  Stream<AiUsageQuotaModel?> watchShopQuota(String shopId) {
    return _firestore
        .collection('ai_usage_quotas')
        .doc(shopId)
        .snapshots()
        .map((s) => s.exists && s.data() != null
            ? AiUsageQuotaModel.fromMap(s.data()!)
            : null);
  }

  @override
  Stream<AiRuntimeConfigModel> watchAiConfig() {
    return _firestore
        .collection('settings')
        .doc('ai_config')
        .snapshots()
        .map((s) => s.exists && s.data() != null
            ? AiRuntimeConfigModel.fromMap(s.data()!)
            : const AiRuntimeConfigModel());
  }

  @override
  Stream<List<AiMonthlyUsageModel>> watchMonthlyUsage({int limit = 6}) {
    return _firestore
        .collection('ai_monthly_usage')
        .orderBy('monthKey', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (s) => s.docs.map((d) => AiMonthlyUsageModel.fromMap(d.data())).toList(),
        );
  }

  @override
  Future<({String jobId, int totalItems, List<String> warnings})>
      createAndProcessImportJob({
    required String shopId,
    required List<AiUploadFileInput> files,
    String sellerNotes = '',
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final uid = _auth.currentUser?.uid ?? '';
      final totalInlineBytes =
          files.fold<int>(0, (total, f) => total + f.bytes.length);
      final useStorageUpload = totalInlineBytes > 2 * 1024 * 1024;

      if (useStorageUpload && _auth.currentUser != null) {
        try {
          final tokenResult = await _auth.currentUser!.getIdTokenResult();
          final claims = tokenResult.claims ?? const <String, dynamic>{};
          final claimsMatch = claims['sellerApproved'] == true &&
              claims['active'] == true &&
              claims['role'] == 'seller' &&
              claims['shopId'] == shopId;
          if (!claimsMatch) {
            try {
              await _functions.httpsCallable('syncMyAuthClaims').call<void>();
            } finally {
              await _auth.currentUser!.getIdToken(true);
            }
          }
        } catch (_) {
          // Best-effort sync; Storage rules remain authoritative.
        }
      }

      final stagingJobId = _jobs.doc().id;
      final filePayloads = <Map<String, dynamic>>[];

      for (int i = 0; i < files.length; i++) {
        final f = files[i];
        onProgress?.call((i + 0.2) / (files.length + 1));
        if (useStorageUpload) {
          final safeName =
              f.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_');
          final path =
              'shops/$shopId/imports/$stagingJobId/raw/${i}_$safeName';
          final ref = _storage.ref(path);
          await ref.putData(
            f.bytes,
            SettableMetadata(
              contentType: f.mimeType,
              customMetadata: <String, String>{
                'sellerUid': uid,
                'shopId': shopId,
                'jobId': stagingJobId,
              },
            ),
          );
          filePayloads.add(<String, dynamic>{
            'fileName': f.fileName,
            'claimedMimeType': f.mimeType,
            'storagePath': path,
          });
        } else {
          filePayloads.add(<String, dynamic>{
            'fileName': f.fileName,
            'claimedMimeType': f.mimeType,
            'base64Content': base64Encode(f.bytes),
          });
        }
        onProgress?.call((i + 0.9) / (files.length + 1));
      }

      final callable = _functions.httpsCallable('createAndProcessImportJob');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'files': filePayloads,
        'sellerNotes': sellerNotes,
        'enhanceImages': enhanceImages,
        'whiteBackground': whiteBackground,
        'useAiBackgroundRemoval': useAiBackgroundRemoval,
      });
      onProgress?.call(1.0);
      final res = response.data;
      return (
        jobId: (res['jobId'] as String? ?? ''),
        totalItems: parseInt(res['totalItems']),
        warnings: (res['warnings'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<({String jobId, int totalItems, List<String> warnings})>
      retryFailedImportJob({
    required String jobId,
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  }) async {
    try {
      final callable = _functions.httpsCallable('retryFailedImportJob');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'jobId': jobId,
        'enhanceImages': enhanceImages,
        'whiteBackground': whiteBackground,
        'useAiBackgroundRemoval': useAiBackgroundRemoval,
      });
      final res = response.data;
      return (
        jobId: (res['jobId'] as String? ?? jobId),
        totalItems: parseInt(res['totalItems']),
        warnings: (res['warnings'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<({String enhancedImageUrl, bool usedAiBgRemoval, List<String> warnings})>
      enhanceImportItemImage({
    required String jobId,
    required String itemId,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  }) async {
    try {
      final callable = _functions.httpsCallable('enhanceImportItemImage');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'jobId': jobId,
        'itemId': itemId,
        'whiteBackground': whiteBackground,
        'useAiBackgroundRemoval': useAiBackgroundRemoval,
      });
      final res = response.data;
      return (
        enhancedImageUrl: (res['enhancedImageUrl'] as String? ?? ''),
        usedAiBgRemoval: res['usedAiBackgroundRemoval'] == true,
        warnings: (res['warnings'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<SellerAiChatTurnResult> sendSellerAiChat({
    required String message,
    bool createDraftJob = false,
    List<AiUploadFileInput> images = const <AiUploadFileInput>[],
  }) async {
    try {
      final callable = _functions.httpsCallable('sellerAiAssistantChat');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'message': message,
        'createDraftJob': createDraftJob,
        'images': images
            .map(
              (img) => <String, dynamic>{
                'fileName': img.fileName,
                'claimedMimeType': img.mimeType,
                'base64Content': base64Encode(img.bytes),
              },
            )
            .toList(),
      });
      final res = response.data;
      final extractedList =
          (res['extractedProducts'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map((m) => (m['name'] as String? ?? '').trim())
              .where((s) => s.isNotEmpty)
              .toList();
      return SellerAiChatTurnResult(
        replyEn: (res['replyEn'] as String? ?? '').trim(),
        replyHi: (res['replyHi'] as String? ?? '').trim(),
        createdJobId: (res['jobId'] as String?)?.trim(),
        extractedCount:
            parseInt(res['extractedCount'], fallback: extractedList.length),
        suggestedNames: extractedList,
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<void> updateDraftItem({
    required String sellerUid,
    required ProductImportItem item,
    required ProductImportItem previous,
  }) async {
    final batch = _firestore.batch();
    final itemRef = _jobs.doc(item.jobId).collection('items').doc(item.itemId);
    final nextStatus = item.sellerConfirmed
        ? ImportJobStatus.sellerConfirmed.value
        : ImportJobStatus.draft.value;
    final discountPercent =
        (item.mrp != null && item.mrp! > item.price && item.price > 0)
            ? (((item.mrp! - item.price) / item.mrp!) * 100).round().clamp(1, 95)
            : 0;

    final updates = <String, dynamic>{
      'name': item.name.trim(),
      'nameHi': item.nameHi.trim(),
      'brand': item.brand.trim(),
      'categoryId': item.categoryId.trim(),
      'price': item.price,
      'mrp': item.mrp,
      'discountPercent': discountPercent,
      'quantity': item.quantity,
      'unit': item.unit.trim(),
      'availableStockCount': item.availableStockCount,
      'stockStatus': item.stockStatus.value,
      'description': item.description.trim(),
      'comparisonKey': Product.buildComparisonKey(
        brand: item.brand,
        name: item.name,
        quantity: item.quantity,
        unit: item.unit,
      ),
      'selectedImageMode': item.selectedImageMode,
      'sellerConfirmed': item.sellerConfirmed,
      'status': nextStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (item.sellerConfirmed) {
      updates['confirmedAt'] = FieldValue.serverTimestamp();
    } else {
      updates['confirmedAt'] = FieldValue.delete();
    }
    batch.update(itemRef, updates);

    final logRef = _logs.doc();
    batch.set(logRef, <String, dynamic>{
      'logId': logRef.id,
      'jobId': item.jobId,
      'itemId': item.itemId,
      'shopId': item.shopId,
      'actorUid': sellerUid,
      'actorRole': 'seller',
      'action': 'item_edited',
      'fromStatus': previous.status.value,
      'toStatus': nextStatus,
      'details':
          'Edited "${item.brand} ${item.name}" at ₹${item.price} (${item.quantity} ${item.unit}).',
      'timestamp': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  @override
  Future<void> archiveImportJob({
    required String sellerUid,
    required ProductImportJob job,
  }) async {
    await _jobs.doc(job.jobId).update(<String, dynamic>{
      'status': ImportJobStatus.archived.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<({int submittedCount, List<String> rejectedSummaries})>
      submitJobForReview({
    required String jobId,
    List<String>? itemIds,
  }) async {
    try {
      final callable = _functions.httpsCallable('submitImportJobForReview');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'jobId': jobId,
        'itemIds': ?itemIds,
      });
      final res = response.data;
      final rejectedRaw =
          (res['rejectedItems'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map((m) {
                final errs = (m['errors'] as List<dynamic>? ?? const [])
                    .whereType<String>()
                    .join(', ');
                return '${m['itemId']}: $errs';
              })
              .toList();
      return (
        submittedCount: parseInt(res['submittedCount']),
        rejectedSummaries: rejectedRaw,
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<({int processedCount, List<String> publishedProductIds})>
      adminReviewItems({
    required String jobId,
    required String action,
    required List<String> itemIds,
    String note = '',
  }) async {
    try {
      final callable = _functions.httpsCallable('adminReviewImportItems');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'jobId': jobId,
        'action': action,
        'itemIds': itemIds,
        'note': note,
      });
      final res = response.data;
      return (
        processedCount: parseInt(res['processedCount']),
        publishedProductIds:
            (res['publishedProductIds'] as List<dynamic>? ?? const [])
                .whereType<String>()
                .toList(),
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<({int processedCount, List<String> publishedProductIds})>
      publishApprovedItems({
    required String jobId,
    List<String>? itemIds,
  }) async {
    try {
      final callable = _functions.httpsCallable('publishApprovedImportItems');
      final response = await callable.call<Map<String, dynamic>>(<String, dynamic>{
        'jobId': jobId,
        'itemIds': ?itemIds,
      });
      final res = response.data;
      return (
        processedCount: parseInt(res['processedCount']),
        publishedProductIds:
            (res['publishedProductIds'] as List<dynamic>? ?? const [])
                .whereType<String>()
                .toList(),
      );
    } catch (err) {
      throw _mapFunctionError(err);
    }
  }

  @override
  Future<void> saveAiConfig(AiRuntimeConfigModel config) async {
    await _firestore
        .collection('settings')
        .doc('ai_config')
        .set(config.toFirestoreMap());
  }
}

class NoopAiListingRepository implements AiListingRepository {
  @override
  Stream<List<ProductImportJob>> watchShopImportJobs(
    String shopId, {
    int limit = 25,
  }) =>
      Stream<List<ProductImportJob>>.value(const <ProductImportJob>[]);

  @override
  Stream<List<ProductImportJob>> watchAllImportJobs({int limit = 50}) =>
      Stream<List<ProductImportJob>>.value(const <ProductImportJob>[]);

  @override
  Stream<List<ProductImportItem>> watchJobItems(
    String jobId, {
    int limit = 150,
  }) =>
      Stream<List<ProductImportItem>>.value(const <ProductImportItem>[]);

  @override
  Stream<List<ProductImportItem>> watchAdminReviewQueue({int limit = 120}) =>
      Stream<List<ProductImportItem>>.value(const <ProductImportItem>[]);

  @override
  Stream<List<ProductAuditLogEntry>> watchProductAuditLogs({
    String? shopId,
    String? jobId,
    int limit = 60,
  }) =>
      Stream<List<ProductAuditLogEntry>>.value(const <ProductAuditLogEntry>[]);

  @override
  Stream<AiUsageQuotaModel?> watchShopQuota(String shopId) =>
      Stream<AiUsageQuotaModel?>.value(null);

  @override
  Stream<AiRuntimeConfigModel> watchAiConfig() =>
      Stream<AiRuntimeConfigModel>.value(const AiRuntimeConfigModel());

  @override
  Stream<List<AiMonthlyUsageModel>> watchMonthlyUsage({int limit = 6}) =>
      Stream<List<AiMonthlyUsageModel>>.value(const <AiMonthlyUsageModel>[]);

  @override
  Future<({String jobId, int totalItems, List<String> warnings})>
      createAndProcessImportJob({
    required String shopId,
    required List<AiUploadFileInput> files,
    String sellerNotes = '',
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
    void Function(double progress)? onProgress,
  }) async =>
      throw const AiAssistantException(
        'backend-unavailable',
        'Firebase AI backend is not initialized in this environment.',
      );

  @override
  Future<({String jobId, int totalItems, List<String> warnings})>
      retryFailedImportJob({
    required String jobId,
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  }) async =>
      throw const AiAssistantException(
        'backend-unavailable',
        'Firebase AI backend is not initialized in this environment.',
      );

  @override
  Future<({String enhancedImageUrl, bool usedAiBgRemoval, List<String> warnings})>
      enhanceImportItemImage({
    required String jobId,
    required String itemId,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  }) async =>
      throw const AiAssistantException(
        'backend-unavailable',
        'Firebase AI backend is not initialized in this environment.',
      );

  @override
  Future<SellerAiChatTurnResult> sendSellerAiChat({
    required String message,
    bool createDraftJob = false,
    List<AiUploadFileInput> images = const <AiUploadFileInput>[],
  }) async =>
      throw const AiAssistantException(
        'backend-unavailable',
        'Firebase AI backend is not initialized in this environment.',
      );

  @override
  Future<void> updateDraftItem({
    required String sellerUid,
    required ProductImportItem item,
    required ProductImportItem previous,
  }) async {}

  @override
  Future<void> archiveImportJob({
    required String sellerUid,
    required ProductImportJob job,
  }) async {}

  @override
  Future<({int submittedCount, List<String> rejectedSummaries})>
      submitJobForReview({
    required String jobId,
    List<String>? itemIds,
  }) async =>
      (submittedCount: 0, rejectedSummaries: const <String>[]);

  @override
  Future<({int processedCount, List<String> publishedProductIds})>
      adminReviewItems({
    required String jobId,
    required String action,
    required List<String> itemIds,
    String note = '',
  }) async =>
      (processedCount: 0, publishedProductIds: const <String>[]);

  @override
  Future<({int processedCount, List<String> publishedProductIds})>
      publishApprovedItems({
    required String jobId,
    List<String>? itemIds,
  }) async =>
      (processedCount: 0, publishedProductIds: const <String>[]);

  @override
  Future<void> saveAiConfig(AiRuntimeConfigModel config) async {}
}
