import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;
import 'package:naurangia_bazaar/core/config/ai_backend_config.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/services/media_sync_service.dart';

class AiAssistantException implements Exception {
  const AiAssistantException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class AiExtractedCandidate {
  const AiExtractedCandidate({
    required this.name,
    required this.nameHi,
    required this.brand,
    required this.suggestedCategoryId,
    required this.suggestedCategoryName,
    required this.categoryConfidence,
    required this.price,
    required this.mrp,
    required this.quantity,
    required this.unit,
    required this.availableStockCount,
    required this.stockStatus,
    required this.description,
    required this.matchedImageFileName,
    required this.imageMatchConfidence,
    required this.confidence,
    required this.rawTextSnippet,
    required this.missingFields,
  });

  final String name;
  final String nameHi;
  final String brand;
  final String suggestedCategoryId;
  final String suggestedCategoryName;
  final double categoryConfidence;
  final double price;
  final double? mrp;
  final double quantity;
  final String unit;
  final int availableStockCount;
  final String stockStatus;
  final String description;
  final String matchedImageFileName;
  final double imageMatchConfidence;
  final double confidence;
  final String rawTextSnippet;
  final List<String> missingFields;

  factory AiExtractedCandidate.fromMap(Map<String, dynamic> map) {
    final rawUnit = (map['unit'] as String? ?? 'pcs').trim();
    final unit = AppConfig.supportedUnits.contains(rawUnit) ? rawUnit : 'pcs';
    final rawPrice = parseDouble(map['price']);
    final rawMrp = map['mrp'] != null ? parseDouble(map['mrp']) : null;
    final mrp = (rawMrp != null && rawPrice > 0 && rawMrp >= rawPrice)
        ? rawMrp
        : null;
    final rawQty = parseDouble(map['quantity'], fallback: 1);
    final rawStatus = (map['stockStatus'] as String? ?? 'in_stock').trim();
    final stockStatus =
        (rawStatus == 'in_stock' ||
                rawStatus == 'low_stock' ||
                rawStatus == 'out_of_stock')
            ? rawStatus
            : 'in_stock';

    return AiExtractedCandidate(
      name: (map['name'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      brand: (map['brand'] as String? ?? 'Local').trim().isEmpty
          ? 'Local'
          : (map['brand'] as String).trim(),
      suggestedCategoryId: (map['suggestedCategoryId'] as String? ?? '').trim(),
      suggestedCategoryName:
          (map['suggestedCategoryName'] as String? ?? '').trim(),
      categoryConfidence:
          parseDouble(map['categoryConfidence'], fallback: 0.7),
      price: rawPrice,
      mrp: mrp,
      quantity: rawQty > 0 ? rawQty : 1,
      unit: unit,
      availableStockCount:
          parseInt(map['availableStockCount'], fallback: 10),
      stockStatus: stockStatus,
      description: (map['description'] as String? ?? '').trim(),
      matchedImageFileName:
          (map['matchedImageFileName'] as String? ?? '').trim(),
      imageMatchConfidence: parseDouble(map['imageMatchConfidence']),
      confidence: parseDouble(map['confidence'], fallback: 0.8),
      rawTextSnippet: (map['rawTextSnippet'] as String? ?? '').trim(),
      missingFields: (map['missingFields'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }
}

class AiWorkerChatResponse {
  const AiWorkerChatResponse({
    required this.replyEn,
    required this.replyHi,
    required this.extractedProducts,
    required this.warnings,
    required this.model,
    required this.tokensUsed,
  });

  final String replyEn;
  final String replyHi;
  final List<AiExtractedCandidate> extractedProducts;
  final List<String> warnings;
  final String model;
  final int tokensUsed;
}

class AiWorkerExtractResponse {
  const AiWorkerExtractResponse({
    required this.sourceType,
    required this.extractedProducts,
    required this.warnings,
    required this.model,
    required this.tokensUsed,
  });

  final String sourceType;
  final List<AiExtractedCandidate> extractedProducts;
  final List<String> warnings;
  final String model;
  final int tokensUsed;
}

/// Authenticated HTTP client for the Cloudflare Worker AI Product Assistant.
class AiWorkerClient {
  AiWorkerClient({
    required String baseUrl,
    http.Client? httpClient,
    Future<String?> Function()? idTokenProvider,
  })  : _baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), ''),
        _httpClient = httpClient ?? http.Client(),
        _idTokenProvider = idTokenProvider;

  final String _baseUrl;
  final http.Client _httpClient;
  final Future<String?> Function()? _idTokenProvider;

  bool get isConfigured => _baseUrl.isNotEmpty;

  Future<Map<String, dynamic>> _postJson(
    String route,
    Map<String, dynamic> payload,
  ) async {
    if (!isConfigured) {
      throw const AiAssistantException(
        'backend-unavailable',
        'AI Worker URL is not configured.',
      );
    }
    final token = (await _idTokenProvider?.call())?.trim() ?? '';
    if (token.isEmpty) {
      throw const AiAssistantException(
        'unauthenticated',
        'Please sign in with an approved seller or admin account first.',
      );
    }

    final uri = Uri.parse('$_baseUrl$route');
    late final http.Response res;
    try {
      res = await _httpClient
          .post(
            uri,
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 60));
    } catch (err) {
      throw AiAssistantException(
        'network-error',
        'Could not reach AI Worker backend: $err',
      );
    }

    Map<String, dynamic> decoded = const <String, dynamic>{};
    if (res.body.trim().isNotEmpty) {
      try {
        final raw = jsonDecode(res.body);
        if (raw is Map) {
          decoded = Map<String, dynamic>.from(raw);
        }
      } catch (_) {
        // Non-JSON upstream error body handled below.
      }
    }

    if (res.statusCode < 200 || res.statusCode >= 300 || decoded['ok'] == false) {
      final code = (decoded['code'] as String? ??
              (res.statusCode == 401
                  ? 'unauthenticated'
                  : res.statusCode == 403
                      ? 'permission-denied'
                      : 'worker-error'))
          .trim();
      final message = (decoded['error'] as String? ??
              'AI Worker failed with HTTP ${res.statusCode}.')
          .trim();
      throw AiAssistantException(code, message);
    }

    return decoded;
  }

  Future<AiWorkerChatResponse> sendChat({
    required String message,
    required String shopId,
    required String shopName,
    String sellerNotes = '',
    List<Map<String, String>> categories = const <Map<String, String>>[],
    List<Map<String, String>> images = const <Map<String, String>>[],
  }) async {
    final decoded = await _postJson('/chat', <String, dynamic>{
      'message': message,
      'shopId': shopId,
      'shopName': shopName,
      if (sellerNotes.trim().isNotEmpty) 'sellerNotes': sellerNotes.trim(),
      'categories': categories,
      'images': images,
    });

    final products = (decoded['extractedProducts'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => AiExtractedCandidate.fromMap(Map<String, dynamic>.from(m)))
        .where((c) => c.name.isNotEmpty)
        .toList();

    return AiWorkerChatResponse(
      replyEn: (decoded['replyEn'] as String? ?? '').trim(),
      replyHi: (decoded['replyHi'] as String? ?? '').trim(),
      extractedProducts: products,
      warnings: (decoded['warnings'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      model: (decoded['model'] as String? ?? 'gemini-2.5-flash').trim(),
      tokensUsed: parseInt(decoded['tokensUsed']),
    );
  }

  Future<AiWorkerExtractResponse> extractFiles({
    required String shopId,
    required String shopName,
    String sellerNotes = '',
    List<Map<String, String>> categories = const <Map<String, String>>[],
    List<Map<String, String>> files = const <Map<String, String>>[],
  }) async {
    final decoded = await _postJson('/extract', <String, dynamic>{
      'shopId': shopId,
      'shopName': shopName,
      if (sellerNotes.trim().isNotEmpty) 'sellerNotes': sellerNotes.trim(),
      'categories': categories,
      'files': files,
    });

    final products = (decoded['extractedProducts'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => AiExtractedCandidate.fromMap(Map<String, dynamic>.from(m)))
        .where((c) => c.name.isNotEmpty)
        .toList();

    return AiWorkerExtractResponse(
      sourceType: (decoded['sourceType'] as String? ?? 'mixed').trim(),
      extractedProducts: products,
      warnings: (decoded['warnings'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      model: (decoded['model'] as String? ?? 'gemini-2.5-flash').trim(),
      tokensUsed: parseInt(decoded['tokensUsed']),
    );
  }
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
    AiWorkerClient? workerClient,
    BazaarImageService? imageService,
    MediaSyncService? mediaSyncService,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _functions = functions ?? AiBackendConfig.getFunctions(),
        _storage = storage ?? AiBackendConfig.getStorage(),
        _auth = auth ?? FirebaseAuth.instance,
        _imageService = imageService ?? BazaarImageService(),
        _preferWorker = workerClient != null ||
            (AiBackendConfig.useWorkerAiBackend && !AppConfig.useFirebaseEmulators) {
    _workerClient = workerClient ??
        AiWorkerClient(
          baseUrl: AiBackendConfig.aiWorkerUrl,
          idTokenProvider: () async => _auth.currentUser?.getIdToken(),
        );
    _mediaSync = mediaSyncService ??
        MediaSyncService(
          firestore: _firestore,
          imageService: _imageService,
        );
  }

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;
  final BazaarImageService _imageService;
  final bool _preferWorker;
  late final AiWorkerClient _workerClient;
  late final MediaSyncService _mediaSync;

  bool get _useWorker => _preferWorker && _workerClient.isConfigured;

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

  Future<({String shopId, String shopName, List<Map<String, String>> categories})>
      _loadSellerAndCategoriesContext(String? explicitShopId) async {
    final uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      throw const AiAssistantException(
        'unauthenticated',
        'Please sign in first to use the AI Product Assistant.',
      );
    }

    var shopId = (explicitShopId ?? '').trim();
    if (shopId.isEmpty) {
      final userSnap = await _firestore.collection('users').doc(uid).get();
      shopId = (userSnap.data()?['shopId'] as String? ?? '').trim();
    }
    var shopName = shopId.isNotEmpty ? shopId : 'Naurangia Bazaar';
    if (shopId.isNotEmpty) {
      final shopSnap = await _firestore.collection('shops').doc(shopId).get();
      final name = (shopSnap.data()?['name'] as String? ?? '').trim();
      if (name.isNotEmpty) shopName = name;
    }

    final catSnap = await _firestore
        .collection('categories')
        .where('isActive', isEqualTo: true)
        .get();
    final categories = catSnap.docs
        .map((d) {
          final data = d.data();
          return <String, String>{
            'categoryId': (data['categoryId'] as String? ?? d.id).trim(),
            'nameEn': (data['nameEn'] as String? ?? '').trim(),
            'nameHi': (data['nameHi'] as String? ?? '').trim(),
          };
        })
        .where((c) => c['categoryId']!.isNotEmpty && c['nameEn']!.isNotEmpty)
        .toList();

    return (shopId: shopId, shopName: shopName, categories: categories);
  }

  Future<String?> _tryCompressProductDataUri(AiUploadFileInput file) async {
    try {
      final compressed = await _imageService.processBytesForSlot(
        file.bytes,
        BazaarImageSlot.productPhoto,
      );
      return compressed.dataUri;
    } catch (_) {
      return null;
    }
  }

  String _matchImageDataUri(
    AiExtractedCandidate candidate,
    Map<String, String> imageDataUrisByName,
  ) {
    if (imageDataUrisByName.isEmpty) return '';
    final wanted = candidate.matchedImageFileName.trim().toLowerCase();
    if (wanted.isNotEmpty) {
      for (final entry in imageDataUrisByName.entries) {
        if (entry.key.toLowerCase() == wanted ||
            entry.key.toLowerCase().contains(wanted) ||
            wanted.contains(entry.key.toLowerCase())) {
          return entry.value;
        }
      }
    }
    if (imageDataUrisByName.length == 1) {
      return imageDataUrisByName.values.first;
    }
    return '';
  }

  Future<String> _persistSparkDraftJob({
    required String sellerUid,
    required String shopId,
    required String sourceType,
    required List<Map<String, dynamic>> fileManifests,
    required String sellerNotes,
    required String modelUsed,
    required int tokensUsed,
    required List<AiExtractedCandidate> candidates,
    required Map<String, String> imageDataUrisByName,
  }) async {
    final jobRef = _jobs.doc();
    final jobId = jobRef.id;
    final itemsCol = jobRef.collection('items');

    var missingInfoCount = 0;
    final preparedItems = <({DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> data})>[];
    for (final c in candidates) {
      final itemRef = itemsCol.doc();
      final matchedUri = _matchImageDataUri(c, imageDataUrisByName);
      final missing = Set<String>.from(c.missingFields);
      if (matchedUri.isEmpty) {
        missing.add('image');
      } else {
        missing.remove('image');
      }
      if (missing.isNotEmpty) missingInfoCount++;

      final discountPercent = (c.mrp != null && c.mrp! > c.price && c.price > 0)
          ? (((c.mrp! - c.price) / c.mrp!) * 100).round().clamp(1, 95)
          : 0;

      preparedItems.add((
        ref: itemRef,
        data: <String, dynamic>{
          'itemId': itemRef.id,
          'jobId': jobId,
          'sellerUid': sellerUid,
          'shopId': shopId,
          'status': ImportJobStatus.draft.value,
          'name': c.name,
          'nameHi': c.nameHi,
          'brand': c.brand,
          'categoryId': c.suggestedCategoryId,
          'suggestedCategoryName': c.suggestedCategoryName,
          'categoryConfidence': c.categoryConfidence,
          'price': c.price,
          'mrp': c.mrp,
          'discountPercent': discountPercent,
          'quantity': c.quantity,
          'unit': c.unit,
          'availableStockCount': c.availableStockCount,
          'stockStatus': c.stockStatus,
          'description': c.description,
          'comparisonKey': Product.buildComparisonKey(
            brand: c.brand,
            name: c.name,
            quantity: c.quantity,
            unit: c.unit,
          ),
          'originalImagePaths': const <String>[],
          'originalImageUrls':
              matchedUri.isNotEmpty ? <String>[matchedUri] : const <String>[],
          'enhancedImagePath': '',
          'enhancedImageUrl': '',
          'selectedImageMode': 'original',
          'imageEnhancementStatus': 'none',
          'imageMatchConfidence': matchedUri.isNotEmpty ? c.imageMatchConfidence : 0.0,
          'imageWidth': 0,
          'imageHeight': 0,
          'imageSizeBytes': 0,
          'aiExtraction': <String, dynamic>{
            'rawTextSnippet': c.rawTextSnippet,
            'confidence': c.confidence,
            'model': modelUsed,
          },
          'missingFields': missing.toList(),
          'validationErrors': const <String>[],
          'duplicateCandidates': const <Map<String, dynamic>>[],
          'sellerConfirmed': false,
          'adminApproved': false,
          'adminNote': '',
          'publishedProductId': '',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      ));
    }

    final batch = _firestore.batch();
    batch.set(jobRef, <String, dynamic>{
      'jobId': jobId,
      'sellerUid': sellerUid,
      'shopId': shopId,
      'status': ImportJobStatus.draft.value,
      'sourceType': sourceType,
      'files': fileManifests.take(5).toList(),
      'totalItems': preparedItems.length,
      'draftCount': preparedItems.length,
      'confirmedCount': 0,
      'approvedCount': 0,
      'publishedCount': 0,
      'rejectedCount': 0,
      'needsCorrectionCount': 0,
      'missingInfoCount': missingInfoCount,
      'duplicateAlertCount': 0,
      'retryCount': 0,
      'maxRetries': 3,
      'errorMessage': '',
      'aiModelUsed': modelUsed,
      'estimatedTokens': tokensUsed,
      'estimatedCostUsd': 0.0,
      'sellerNotes': sellerNotes.trim().length > 500
          ? sellerNotes.trim().substring(0, 500)
          : sellerNotes.trim(),
      'adminReviewNote': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final firstBatchLimit = 400;
    for (final entry in preparedItems.take(firstBatchLimit)) {
      batch.set(entry.ref, entry.data);
    }

    final logRef = _logs.doc();
    batch.set(logRef, <String, dynamic>{
      'logId': logRef.id,
      'jobId': jobId,
      'shopId': shopId,
      'actorUid': sellerUid,
      'actorRole': 'seller',
      'action': 'ai_extracted',
      'fromStatus': 'PROCESSING',
      'toStatus': ImportJobStatus.draft.value,
      'details':
          'Worker AI extracted ${preparedItems.length} draft item(s) via $modelUsed.',
      'timestamp': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    if (preparedItems.length > firstBatchLimit) {
      final overflowBatch = _firestore.batch();
      for (final entry in preparedItems.skip(firstBatchLimit)) {
        overflowBatch.set(entry.ref, entry.data);
      }
      await overflowBatch.commit();
    }

    return jobId;
  }

  Map<String, dynamic> _computeSparkJobSummaryMap(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> allItemDocs,
    Map<String, String> overriddenStatuses, {
    bool isAdminUpdate = false,
  }) {
    var draftCount = 0;
    var confirmedCount = 0;
    var pendingReviewCount = 0;
    var approvedCount = 0;
    var publishedCount = 0;
    var rejectedCount = 0;
    var needsCorrectionCount = 0;
    var missingInfoCount = 0;

    for (final doc in allItemDocs) {
      final d = doc.data();
      final st = overriddenStatuses[doc.id] ??
          (d['status'] as String? ?? 'DRAFT').trim();
      if (st == 'DRAFT') {
        draftCount++;
      } else if (st == 'SELLER_CONFIRMED') {
        confirmedCount++;
      } else if (st == 'PENDING_ADMIN_REVIEW') {
        pendingReviewCount++;
      } else if (st == 'APPROVED') {
        approvedCount++;
      } else if (st == 'PUBLISHED') {
        publishedCount++;
      } else if (st == 'REJECTED') {
        rejectedCount++;
      } else if (st == 'NEEDS_CORRECTION') {
        needsCorrectionCount++;
      }
      if (d['missingFields'] is List && (d['missingFields'] as List).isNotEmpty) {
        missingInfoCount++;
      }
    }

    var jobStatus = ImportJobStatus.draft.value;
    final total = allItemDocs.length;
    if (total > 0) {
      if (publishedCount == total) {
        jobStatus = ImportJobStatus.published.value;
      } else if (approvedCount + publishedCount == total) {
        jobStatus = ImportJobStatus.approved.value;
      } else if (pendingReviewCount > 0) {
        jobStatus = ImportJobStatus.pendingAdminReview.value;
      } else if (needsCorrectionCount > 0) {
        jobStatus = ImportJobStatus.needsCorrection.value;
      } else if (rejectedCount == total) {
        jobStatus = ImportJobStatus.rejected.value;
      } else if (confirmedCount == total) {
        jobStatus = ImportJobStatus.sellerConfirmed.value;
      }
    }

    return <String, dynamic>{
      'status': jobStatus,
      'totalItems': total,
      'draftCount': draftCount,
      'confirmedCount': confirmedCount,
      if (isAdminUpdate) 'approvedCount': approvedCount,
      if (isAdminUpdate) 'publishedCount': publishedCount,
      'rejectedCount': rejectedCount,
      'needsCorrectionCount': needsCorrectionCount,
      'missingInfoCount': missingInfoCount,
      'updatedAt': FieldValue.serverTimestamp(),
    };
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
    if (_useWorker) {
      try {
        if (files.isEmpty) {
          throw const AiAssistantException(
            'invalid-argument',
            'Please select at least one file or photo.',
          );
        }
        onProgress?.call(0.15);
        final ctx = await _loadSellerAndCategoriesContext(shopId);
        final sellerUid = _auth.currentUser?.uid ?? '';
        final imageDataUris = <String, String>{};
        final workerFiles = <Map<String, String>>[];
        final manifests = <Map<String, dynamic>>[];

        for (int i = 0; i < files.length; i++) {
          final f = files[i];
          onProgress?.call(0.15 + ((i + 1) / (files.length + 1)) * 0.35);
          final isImg = f.mimeType.startsWith('image/');
          var sendBase64 = base64Encode(f.bytes);
          var sendMime = f.mimeType;

          if (isImg) {
            final compressedUri = await _tryCompressProductDataUri(f);
            if (compressedUri != null) {
              imageDataUris[f.fileName] = compressedUri;
              final comma = compressedUri.indexOf(';base64,');
              if (comma != -1) {
                sendBase64 = compressedUri.substring(comma + 8);
                sendMime = 'image/jpeg';
              }
            }
          }

          workerFiles.add(<String, String>{
            'fileName': f.fileName,
            'claimedMimeType': sendMime,
            'base64Content': sendBase64,
          });

          final ext = f.fileName.contains('.')
              ? f.fileName.split('.').last.toLowerCase()
              : (isImg ? 'jpg' : 'txt');
          manifests.add(<String, dynamic>{
            'fileId': 'f_${i + 1}',
            'originalName': f.fileName.length > 200
                ? f.fileName.substring(0, 200)
                : f.fileName,
            'sanitizedName': f.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_'),
            'detectedMimeType': sendMime,
            'extension': ext,
            'sizeBytes': f.bytes.length,
            'storagePath': 'worker-inline/${f.fileName}',
            'kind': isImg ? 'image' : 'document',
          });
        }

        onProgress?.call(0.65);
        final res = await _workerClient.extractFiles(
          shopId: ctx.shopId.isNotEmpty ? ctx.shopId : shopId,
          shopName: ctx.shopName,
          sellerNotes: sellerNotes,
          categories: ctx.categories,
          files: workerFiles,
        );
        if (res.extractedProducts.isEmpty) {
          throw const AiAssistantException(
            'no-products-extracted',
            'AI could not find any product rows or items in the uploaded file(s).',
          );
        }

        onProgress?.call(0.85);
        final jobId = await _persistSparkDraftJob(
          sellerUid: sellerUid,
          shopId: ctx.shopId.isNotEmpty ? ctx.shopId : shopId,
          sourceType: res.sourceType,
          fileManifests: manifests,
          sellerNotes: sellerNotes,
          modelUsed: res.model,
          tokensUsed: res.tokensUsed,
          candidates: res.extractedProducts,
          imageDataUrisByName: imageDataUris,
        );
        onProgress?.call(1.0);
        return (
          jobId: jobId,
          totalItems: res.extractedProducts.length,
          warnings: res.warnings,
        );
      } catch (err) {
        throw _mapFunctionError(err);
      }
    }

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
    if (_useWorker) {
      throw const AiAssistantException(
        'failed-precondition',
        'Please re-upload your file(s) in Bulk Upload to start a fresh AI extraction.',
      );
    }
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
    if (_useWorker) {
      throw const AiAssistantException(
        'failed-precondition',
        'Photos are already compressed client-side for Spark mode. Edit the draft item or use Product Form if you want to upload another photo.',
      );
    }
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
    if (_useWorker) {
      try {
        final ctx = await _loadSellerAndCategoriesContext(null);
        final sellerUid = _auth.currentUser?.uid ?? '';
        final imageDataUris = <String, String>{};
        final workerImages = <Map<String, String>>[];

        for (final img in images.take(6)) {
          final compressedUri = await _tryCompressProductDataUri(img);
          var sendB64 = base64Encode(img.bytes);
          var sendMime = img.mimeType;
          if (compressedUri != null) {
            imageDataUris[img.fileName] = compressedUri;
            final comma = compressedUri.indexOf(';base64,');
            if (comma != -1) {
              sendB64 = compressedUri.substring(comma + 8);
              sendMime = 'image/jpeg';
            }
          }
          workerImages.add(<String, String>{
            'fileName': img.fileName,
            'claimedMimeType': sendMime,
            'base64Content': sendB64,
          });
        }

        final res = await _workerClient.sendChat(
          message: message,
          shopId: ctx.shopId,
          shopName: ctx.shopName,
          categories: ctx.categories,
          images: workerImages,
        );

        String? createdJobId;
        if (createDraftJob &&
            res.extractedProducts.isNotEmpty &&
            ctx.shopId.isNotEmpty) {
          createdJobId = await _persistSparkDraftJob(
            sellerUid: sellerUid,
            shopId: ctx.shopId,
            sourceType: workerImages.isNotEmpty ? 'mixed' : 'chat',
            fileManifests: const <Map<String, dynamic>>[],
            sellerNotes: message,
            modelUsed: res.model,
            tokensUsed: res.tokensUsed,
            candidates: res.extractedProducts,
            imageDataUrisByName: imageDataUris,
          );
        }

        final suggestedNames = res.extractedProducts
            .map((e) => e.name)
            .where((n) => n.isNotEmpty)
            .toList();

        return SellerAiChatTurnResult(
          replyEn: createdJobId != null
              ? '${res.replyEn}\n\nCreated draft job ($createdJobId) with ${res.extractedProducts.length} item(s). Review and submit in Drafts & Jobs.'
              : res.replyEn,
          replyHi: createdJobId != null
              ? '${res.replyHi}\n\n${res.extractedProducts.length} उत्पाद ड्राफ़्ट तैयार हो गए हैं। Drafts & Jobs में जांचकर सबमिट करें।'
              : res.replyHi,
          createdJobId: createdJobId,
          extractedCount: res.extractedProducts.length,
          suggestedNames: suggestedNames,
        );
      } catch (err) {
        throw _mapFunctionError(err);
      }
    }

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
    if (_useWorker) {
      try {
        final sellerUid = _auth.currentUser?.uid ?? '';
        final jobRef = _jobs.doc(jobId);
        final jobSnap = await jobRef.get();
        if (!jobSnap.exists) {
          throw const AiAssistantException('not-found', 'Import job not found.');
        }
        final shopId = (jobSnap.data()?['shopId'] as String? ?? '').trim();
        final ctx = await _loadSellerAndCategoriesContext(shopId);
        final catSet = ctx.categories.map((c) => c['categoryId']!).toSet();

        final itemsSnap = await jobRef.collection('items').get();
        final targets = (itemIds != null && itemIds.isNotEmpty)
            ? itemsSnap.docs.where((d) => itemIds.contains(d.id)).toList()
            : itemsSnap.docs.where((d) {
                final st = d.data()['status'] as String? ?? '';
                return st == 'DRAFT' ||
                    st == 'NEEDS_CORRECTION' ||
                    st == 'SELLER_CONFIRMED';
              }).toList();

        if (targets.isEmpty) {
          throw const AiAssistantException(
            'failed-precondition',
            'No draft items eligible for submission.',
          );
        }

        final batch = _firestore.batch();
        final rejectedSummaries = <String>[];
        final overriddenStatuses = <String, String>{};
        var submittedCount = 0;

        for (final doc in targets) {
          final d = doc.data();
          final errors = <String>[];
          final name = (d['name'] as String? ?? '').trim();
          final brand = (d['brand'] as String? ?? '').trim();
          final categoryId = (d['categoryId'] as String? ?? '').trim();
          final price = parseDouble(d['price']);
          final mrp = d['mrp'] != null ? parseDouble(d['mrp']) : null;
          final quantity = parseDouble(d['quantity']);
          final unit = (d['unit'] as String? ?? '').trim();

          if (name.isEmpty) errors.add('Product name is required.');
          if (brand.isEmpty) errors.add('Brand name is required.');
          if (categoryId.isEmpty || (catSet.isNotEmpty && !catSet.contains(categoryId))) {
            errors.add('Valid category is required.');
          }
          if (price <= 0) errors.add('Selling price must be greater than ₹0.');
          if (mrp != null && mrp < price) {
            errors.add('MRP cannot be lower than selling price.');
          }
          if (quantity <= 0) errors.add('Pack quantity must be greater than 0.');
          if (!AppConfig.supportedUnits.contains(unit)) {
            errors.add('Unsupported unit "$unit".');
          }

          if (errors.isNotEmpty) {
            rejectedSummaries.add('${doc.id}: ${errors.join(', ')}');
            batch.update(doc.ref, <String, dynamic>{
              'validationErrors': errors,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            continue;
          }

          overriddenStatuses[doc.id] = ImportJobStatus.pendingAdminReview.value;
          batch.update(doc.ref, <String, dynamic>{
            'status': ImportJobStatus.pendingAdminReview.value,
            'sellerConfirmed': true,
            'validationErrors': const <String>[],
            'confirmedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          submittedCount++;
        }

        if (submittedCount > 0) {
          final summaryUpdate = _computeSparkJobSummaryMap(
            itemsSnap.docs,
            overriddenStatuses,
            isAdminUpdate: false,
          );
          summaryUpdate['confirmedAt'] = FieldValue.serverTimestamp();
          batch.update(jobRef, summaryUpdate);

          final notifRef = _firestore.collection('notifications').doc();
          batch.set(notifRef, <String, dynamic>{
            'notificationId': notifRef.id,
            'recipientUid': null,
            'recipientRole': 'admin',
            'shopId': shopId,
            'title': 'AI Product Import Ready for Review',
            'body': '$submittedCount seller-confirmed item(s) awaiting Admin approval.',
            'type': 'approval',
            'relatedId': jobId,
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
          final logRef = _logs.doc();
          batch.set(logRef, <String, dynamic>{
            'logId': logRef.id,
            'jobId': jobId,
            'shopId': shopId,
            'actorUid': sellerUid,
            'actorRole': 'seller',
            'action': 'submitted_for_review',
            'fromStatus': ImportJobStatus.sellerConfirmed.value,
            'toStatus': ImportJobStatus.pendingAdminReview.value,
            'details': 'Submitted $submittedCount confirmed item(s) for Admin review.',
            'timestamp': FieldValue.serverTimestamp(),
          });
        }

        await batch.commit();
        return (
          submittedCount: submittedCount,
          rejectedSummaries: rejectedSummaries,
        );
      } catch (err) {
        throw _mapFunctionError(err);
      }
    }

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
    if (_useWorker) {
      try {
        final adminUid = _auth.currentUser?.uid ?? '';
        if (adminUid.isEmpty) {
          throw const AiAssistantException(
            'unauthenticated',
            'Admin sign-in required.',
          );
        }
        final jobRef = _jobs.doc(jobId);
        final jobSnap = await jobRef.get();
        if (!jobSnap.exists) {
          throw const AiAssistantException('not-found', 'Import job not found.');
        }
        final jobData = jobSnap.data() ?? const <String, dynamic>{};
        final shopId = (jobData['shopId'] as String? ?? '').trim();
        final sellerUid = (jobData['sellerUid'] as String? ?? '').trim();
        final shopSnap = await _firestore.collection('shops').doc(shopId).get();
        final shopData = shopSnap.data() ?? const <String, dynamic>{};
        final areaId = (shopData['areaId'] as String? ?? '').trim();
        final shopPublic = shopData['isApproved'] == true &&
            shopData['isActive'] == true &&
            shopData['storefrontPaused'] != true;

        final allItemsSnap = await jobRef.collection('items').get();
        final itemsById = {for (final doc in allItemsSnap.docs) doc.id: doc};
        final batch = _firestore.batch();
        final publishedIds = <String>[];
        final mediaToSync = <({String prodId, String imageUrl})>[];
        final overriddenStatuses = <String, String>{};
        var processedCount = 0;

        for (final itemId in itemIds) {
          final itemDoc = itemsById[itemId];
          if (itemDoc == null) continue;
          final itemRef = itemDoc.reference;
          final d = itemDoc.data();
          final cleanNote = note.trim().length > 300
              ? note.trim().substring(0, 300)
              : note.trim();

          if (action == 'reject') {
            overriddenStatuses[itemId] = ImportJobStatus.rejected.value;
            batch.update(itemRef, <String, dynamic>{
              'status': ImportJobStatus.rejected.value,
              'adminApproved': false,
              'adminNote': cleanNote,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            processedCount++;
            continue;
          }

          if (action == 'request_corrections') {
            overriddenStatuses[itemId] = ImportJobStatus.needsCorrection.value;
            batch.update(itemRef, <String, dynamic>{
              'status': ImportJobStatus.needsCorrection.value,
              'sellerConfirmed': false,
              'adminApproved': false,
              'adminNote': cleanNote,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            processedCount++;
            continue;
          }

          if (action == 'approve_only') {
            overriddenStatuses[itemId] = ImportJobStatus.approved.value;
            batch.update(itemRef, <String, dynamic>{
              'status': ImportJobStatus.approved.value,
              'adminApproved': true,
              'adminNote': cleanNote,
              'approvedAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
            processedCount++;
            continue;
          }

          // approve_and_publish
          final existingProdId =
              (d['publishedProductId'] as String? ?? '').trim();
          final isNewProduct = existingProdId.isEmpty;
          final prodRef = isNewProduct
              ? _firestore.collection('products').doc()
              : _firestore.collection('products').doc(existingProdId);

          final origUrls =
              (d['originalImageUrls'] as List<dynamic>? ?? const [])
                  .whereType<String>()
                  .toList();
          final originalUrl = origUrls.isNotEmpty ? origUrls.first : '';
          final enhancedUrl = (d['enhancedImageUrl'] as String? ?? '').trim();
          final selectedMode =
              (d['selectedImageMode'] as String? ?? 'enhanced').trim();
          final primaryImage = selectedMode == 'original'
              ? (originalUrl.isNotEmpty ? originalUrl : enhancedUrl)
              : (enhancedUrl.isNotEmpty ? enhancedUrl : originalUrl);

          final price = parseDouble(d['price']);
          final rawMrp = d['mrp'] != null ? parseDouble(d['mrp']) : null;
          final mrp = (rawMrp != null && rawMrp >= price) ? rawMrp : price;
          final discountPercent = (mrp > price && mrp > 0)
              ? (((mrp - price) / mrp) * 100).round().clamp(1, 95)
              : 0;
          final qty = parseDouble(d['quantity'], fallback: 1);
          final unit = (d['unit'] as String? ?? 'pcs').trim();
          final name = (d['name'] as String? ?? '').trim();
          final brand = (d['brand'] as String? ?? 'Local').trim();

          final prodMap = <String, dynamic>{
            'productId': prodRef.id,
            'shopId': shopId,
            if (areaId.isNotEmpty) 'areaId': areaId,
            'name': name,
            'nameHi': (d['nameHi'] as String? ?? '').trim(),
            'brand': brand,
            'categoryId': (d['categoryId'] as String? ?? 'cat-grocery').trim(),
            'price': price,
            'mrp': mrp,
            'discountPercent': discountPercent,
            'quantity': qty,
            'unit': unit,
            'availableStockCount':
                parseInt(d['availableStockCount'], fallback: 10),
            'stockStatus': (d['stockStatus'] as String? ?? 'in_stock').trim(),
            'imageUrl': primaryImage,
            if (originalUrl.isNotEmpty &&
                enhancedUrl.isNotEmpty &&
                primaryImage != originalUrl)
              'imageUrls': <String>[originalUrl],
            if (originalUrl.isNotEmpty) 'originalImageUrl': originalUrl,
            if (enhancedUrl.isNotEmpty) 'enhancedImageUrl': enhancedUrl,
            'aiSourceJobId': jobId,
            'aiSourceItemId': itemId,
            'description': (d['description'] as String? ?? '').trim(),
            'comparisonKey':
                (d['comparisonKey'] as String? ?? '').trim().isNotEmpty
                    ? (d['comparisonKey'] as String).trim()
                    : Product.buildComparisonKey(
                        brand: brand,
                        name: name,
                        quantity: qty,
                        unit: unit,
                      ),
            'isActive': true,
            'isModeratedBlocked': false,
            'shopPublic': shopPublic,
            'approvalStatus': 'approved',
            'approvalNote': cleanNote,
            'isFeatured': false,
            'orderCount': 0,
            if (isNewProduct) 'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          };
          batch.set(prodRef, prodMap, SetOptions(merge: true));

          overriddenStatuses[itemId] = ImportJobStatus.published.value;
          batch.update(itemRef, <String, dynamic>{
            'status': ImportJobStatus.published.value,
            'adminApproved': true,
            'adminNote': cleanNote,
            'publishedProductId': prodRef.id,
            'approvedAt': FieldValue.serverTimestamp(),
            'publishedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          publishedIds.add(prodRef.id);
          if (primaryImage.startsWith('data:image/')) {
            mediaToSync.add((prodId: prodRef.id, imageUrl: primaryImage));
          }
          processedCount++;
        }

        final summaryUpdate = _computeSparkJobSummaryMap(
          allItemsSnap.docs,
          overriddenStatuses,
          isAdminUpdate: true,
        );
        if (note.trim().isNotEmpty) {
          summaryUpdate['adminReviewNote'] = note.trim().length > 500
              ? note.trim().substring(0, 500)
              : note.trim();
        }
        summaryUpdate['reviewedAt'] = FieldValue.serverTimestamp();
        if (publishedIds.isNotEmpty) {
          summaryUpdate['publishedAt'] = FieldValue.serverTimestamp();
        }
        batch.update(jobRef, summaryUpdate);

        final logRef = _logs.doc();
        batch.set(logRef, <String, dynamic>{
          'logId': logRef.id,
          'jobId': jobId,
          'shopId': shopId,
          'actorUid': adminUid,
          'actorRole': 'admin',
          'action': 'admin_$action',
          'fromStatus': ImportJobStatus.pendingAdminReview.value,
          'toStatus': action == 'approve_and_publish'
              ? ImportJobStatus.published.value
              : action == 'approve_only'
                  ? ImportJobStatus.approved.value
                  : action == 'reject'
                      ? ImportJobStatus.rejected.value
                      : ImportJobStatus.needsCorrection.value,
          'details': 'Admin processed $processedCount item(s) ($action).',
          'timestamp': FieldValue.serverTimestamp(),
        });

        if (sellerUid.isNotEmpty && processedCount > 0) {
          final notifRef = _firestore.collection('notifications').doc();
          batch.set(notifRef, <String, dynamic>{
            'notificationId': notifRef.id,
            'recipientUid': sellerUid,
            'recipientRole': 'seller',
            'shopId': shopId,
            'title': action == 'approve_and_publish'
                ? 'AI Products Published Live'
                : 'AI Import Review Update',
            'body': action == 'approve_and_publish'
                ? '$processedCount product(s) approved & published to Naurangia Bazaar.'
                : '$processedCount product(s) updated: $action.',
            'type': 'approval',
            'relatedId': jobId,
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        await batch.commit();

        for (final m in mediaToSync) {
          try {
            await _mediaSync.syncImage(
              mediaId: MediaSyncService.productPhotoMediaId(m.prodId),
              shopId: shopId,
              targetType: 'product',
              targetId: m.prodId,
              imageValue: m.imageUrl,
            );
          } catch (_) {
            // Non-fatal: product doc already stores inline compressed image.
          }
        }

        return (
          processedCount: processedCount,
          publishedProductIds: publishedIds,
        );
      } catch (err) {
        throw _mapFunctionError(err);
      }
    }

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
    if (_useWorker) {
      var targetIds = itemIds ?? const <String>[];
      if (targetIds.isEmpty) {
        final approvedSnap = await _jobs
            .doc(jobId)
            .collection('items')
            .where('status', isEqualTo: 'APPROVED')
            .get();
        targetIds = approvedSnap.docs.map((d) => d.id).toList();
      }
      if (targetIds.isEmpty) {
        return (processedCount: 0, publishedProductIds: const <String>[]);
      }
      return adminReviewItems(
        jobId: jobId,
        action: 'approve_and_publish',
        itemIds: targetIds,
      );
    }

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
