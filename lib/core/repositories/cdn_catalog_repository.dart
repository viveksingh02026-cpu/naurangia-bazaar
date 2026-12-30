import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Result wrapper returned by [CdnCatalogRepository] indicating whether the
/// payload came from network, fresh local cache, or stale offline fallback.
class CdnFetchResult<T> {
  const CdnFetchResult({
    required this.data,
    required this.isFromCache,
    required this.isStaleFallback,
    this.cachedAt,
    this.errorMessage,
  });

  final T data;
  final bool isFromCache;
  final bool isStaleFallback;
  final DateTime? cachedAt;
  final String? errorMessage;
}

class CdnAreaSummary {
  const CdnAreaSummary({
    required this.areaId,
    required this.nameEn,
    required this.nameHi,
    this.pinCode = '',
    this.sortOrder = 0,
    this.bannerEnabled = true,
    this.deliveryEnabled = true,
    this.ordersEnabled = true,
    this.customNotice = '',
  });

  final String areaId;
  final String nameEn;
  final String nameHi;
  final String pinCode;
  final int sortOrder;
  final bool bannerEnabled;
  final bool deliveryEnabled;
  final bool ordersEnabled;
  final String customNotice;

  factory CdnAreaSummary.fromJson(Map<String, dynamic> map) {
    return CdnAreaSummary(
      areaId: (map['areaId'] as String? ?? '').trim(),
      nameEn: (map['nameEn'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      pinCode: (map['pinCode'] as String? ?? '').trim(),
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      bannerEnabled: map['bannerEnabled'] as bool? ?? true,
      deliveryEnabled: map['deliveryEnabled'] as bool? ?? true,
      ordersEnabled: map['ordersEnabled'] as bool? ?? true,
      customNotice: (map['customNotice'] as String? ?? '').trim(),
    );
  }

  MarketArea toMarketArea() {
    return MarketArea(
      areaId: areaId,
      nameEn: nameEn,
      nameHi: nameHi,
      pinCode: pinCode,
      sortOrder: sortOrder,
      isActive: true,
      bannerEnabled: bannerEnabled,
      deliveryEnabled: deliveryEnabled,
      ordersEnabled: ordersEnabled,
      customNotice: customNotice,
    );
  }
}

class CdnCategorySummary {
  const CdnCategorySummary({
    required this.categoryId,
    required this.nameEn,
    this.nameHi = '',
    this.iconKey = 'category',
    this.imageUrl = '',
    this.thumbUrl = '',
    this.bgColorHex = '',
    this.sortOrder = 0,
    this.updatedAt,
  });

  final String categoryId;
  final String nameEn;
  final String nameHi;
  final String iconKey;
  final String imageUrl;
  final String thumbUrl;
  final String bgColorHex;
  final int sortOrder;
  final DateTime? updatedAt;

  factory CdnCategorySummary.fromJson(Map<String, dynamic> map) {
    final rawUpdated = map['updatedAt'] as String?;
    final id = (map['categoryId'] as String? ?? '').trim();
    final nameEn = (map['nameEn'] as String? ?? id).trim();
    return CdnCategorySummary(
      categoryId: id,
      nameEn: nameEn.isNotEmpty ? nameEn : id,
      nameHi: (map['nameHi'] as String? ?? nameEn).trim(),
      iconKey: (map['iconKey'] as String? ?? id).trim(),
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      thumbUrl: (map['thumbUrl'] as String? ?? '').trim(),
      bgColorHex: (map['bgColorHex'] as String? ?? '').trim(),
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      updatedAt: rawUpdated != null ? DateTime.tryParse(rawUpdated) : null,
    );
  }

  MarketCategory toMarketCategory([CdnCatalogRepository? cdn]) {
    final preferred = thumbUrl.isNotEmpty ? thumbUrl : imageUrl;
    var resolved = cdn != null ? cdn.resolveUrl(preferred) : preferred;
    if (resolved.isNotEmpty &&
        !resolved.startsWith('data:') &&
        updatedAt != null &&
        !resolved.contains('v=')) {
      final sep = resolved.contains('?') ? '&' : '?';
      resolved = '$resolved${sep}v=${updatedAt!.millisecondsSinceEpoch}';
    }
    return MarketCategory(
      categoryId: categoryId,
      nameEn: nameEn,
      nameHi: nameHi.isNotEmpty ? nameHi : nameEn,
      iconKey: iconKey.isNotEmpty ? iconKey : categoryId,
      imageUrl: resolved,
      bgColorHex: bgColorHex,
      sortOrder: sortOrder,
      isActive: true,
      updatedAt: updatedAt,
    );
  }
}

class CdnShopSummary {
  const CdnShopSummary({
    required this.shopId,
    required this.areaId,
    required this.areaName,
    required this.name,
    this.nameHi = '',
    this.address = '',
    this.landmark = '',
    this.phone = '',
    this.whatsapp = '',
    this.openingHours = '',
    this.description = '',
    this.categoryId = '',
    this.categoryName = '',
    this.isOpen = true,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.photoUrl = '',
    this.thumbUrl = '',
    this.posterUrl = '',
    this.updatedAt,
  });

  final String shopId;
  final String areaId;
  final String areaName;
  final String name;
  final String nameHi;
  final String address;
  final String landmark;
  final String phone;
  final String whatsapp;
  final String openingHours;
  final String description;
  final String categoryId;
  final String categoryName;
  final bool isOpen;
  final double ratingAvg;
  final int ratingCount;
  final String photoUrl;
  final String thumbUrl;
  final String posterUrl;
  final DateTime? updatedAt;

  factory CdnShopSummary.fromJson(Map<String, dynamic> map) {
    final rawUpdated = map['updatedAt'] as String?;
    return CdnShopSummary(
      shopId: (map['shopId'] as String? ?? '').trim(),
      areaId: (map['areaId'] as String? ?? '').trim(),
      areaName: (map['areaName'] as String? ?? '').trim(),
      name: (map['name'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      address: (map['address'] as String? ?? '').trim(),
      landmark: (map['landmark'] as String? ?? '').trim(),
      phone: (map['phone'] as String? ?? '').trim(),
      whatsapp: (map['whatsapp'] as String? ?? '').trim(),
      openingHours: (map['openingHours'] as String? ?? '').trim(),
      description: (map['description'] as String? ?? '').trim(),
      categoryId: (map['categoryId'] as String? ?? '').trim(),
      categoryName: (map['categoryName'] as String? ?? '').trim(),
      isOpen: map['isOpen'] as bool? ?? true,
      ratingAvg: (map['ratingAvg'] as num?)?.toDouble() ?? 0,
      ratingCount: (map['ratingCount'] as num?)?.toInt() ?? 0,
      photoUrl: (map['photoUrl'] as String? ?? '').trim(),
      thumbUrl: (map['thumbUrl'] as String? ?? '').trim(),
      posterUrl: (map['posterUrl'] as String? ?? '').trim(),
      updatedAt: rawUpdated != null ? DateTime.tryParse(rawUpdated) : null,
    );
  }

  Shop toShop(CdnCatalogRepository cdn) {
    final resolvedLogo = cdn.resolveUrl(
      thumbUrl.isNotEmpty ? thumbUrl : photoUrl,
    );
    final resolvedPoster = cdn.resolveUrl(posterUrl);
    return Shop(
      shopId: shopId,
      name: name,
      nameHi: nameHi,
      ownerName: '',
      phone: phone,
      whatsapp: whatsapp,
      address: address,
      landmark: landmark,
      description: description,
      openingHours: openingHours.isNotEmpty
          ? openingHours
          : '08:00 AM - 09:00 PM',
      imageUrl: resolvedLogo,
      posterUrl: resolvedPoster,
      isOpen: isOpen,
      isApproved: true,
      isActive: true,
      areaId: areaId.isNotEmpty ? areaId : 'naurangia',
      areaName: areaName.isNotEmpty ? areaName : 'Naurangia',
      categoryId: categoryId.isNotEmpty ? categoryId : 'cat-grocery',
      categoryName: categoryName.isNotEmpty ? categoryName : 'Grocery',
      verificationStatus: VerificationStatus.approved,
      ratingAvg: ratingAvg,
      ratingCount: ratingCount,
      updatedAt: updatedAt,
    );
  }
}

class CdnProductSummary {
  const CdnProductSummary({
    required this.productId,
    required this.shopId,
    required this.name,
    this.nameHi = '',
    this.brand = '',
    this.categoryId = '',
    this.price = 0,
    this.mrp = 0,
    this.discountPercent = 0,
    this.quantity = 1,
    this.unit = '',
    this.stockStatus = 'in_stock',
    this.description = '',
    this.comparisonKey = '',
    this.photoUrl = '',
    this.thumbUrl = '',
    this.updatedAt,
  });

  final String productId;
  final String shopId;
  final String name;
  final String nameHi;
  final String brand;
  final String categoryId;
  final double price;
  final double mrp;
  final double discountPercent;
  final double quantity;
  final String unit;
  final String stockStatus;
  final String description;
  final String comparisonKey;
  final String photoUrl;
  final String thumbUrl;
  final DateTime? updatedAt;

  factory CdnProductSummary.fromJson(Map<String, dynamic> map) {
    final rawUpdated = map['updatedAt'] as String?;
    return CdnProductSummary(
      productId: (map['productId'] as String? ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      name: (map['name'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      brand: (map['brand'] as String? ?? '').trim(),
      categoryId: (map['categoryId'] as String? ?? '').trim(),
      price: (map['price'] as num?)?.toDouble() ?? 0,
      mrp: (map['mrp'] as num?)?.toDouble() ?? 0,
      discountPercent: (map['discountPercent'] as num?)?.toDouble() ?? 0,
      quantity: (map['quantity'] as num?)?.toDouble() ?? 1,
      unit: (map['unit'] as String? ?? '').trim(),
      stockStatus: (map['stockStatus'] as String? ?? 'in_stock').trim(),
      description: (map['description'] as String? ?? '').trim(),
      comparisonKey: (map['comparisonKey'] as String? ?? '').trim(),
      photoUrl: (map['photoUrl'] as String? ?? '').trim(),
      thumbUrl: (map['thumbUrl'] as String? ?? '').trim(),
      updatedAt: rawUpdated != null ? DateTime.tryParse(rawUpdated) : null,
    );
  }

  Product toProduct(CdnCatalogRepository cdn) {
    final resolvedPhoto = cdn.resolveUrl(
      thumbUrl.isNotEmpty ? thumbUrl : photoUrl,
    );
    return Product(
      productId: productId,
      shopId: shopId,
      name: name,
      nameHi: nameHi,
      brand: brand,
      categoryId: categoryId,
      price: price,
      mrp: mrp > price ? mrp : null,
      quantity: quantity,
      unit: unit,
      stockStatus: StockStatus.fromString(stockStatus),
      imageUrl: resolvedPhoto,
      description: description,
      comparisonKey: comparisonKey,
      isActive: true,
      isModeratedBlocked: false,
      shopPublic: true,
      approvalStatus: ProductApprovalStatus.approved,
      updatedAt: updatedAt,
    );
  }
}

class CdnBannerSummary {
  const CdnBannerSummary({
    required this.bannerId,
    required this.title,
    this.titleHi = '',
    this.subtitle = '',
    this.subtitleHi = '',
    this.badgeText = '',
    this.imageUrl = '',
    this.thumbUrl = '',
    this.placement = 'home_hero',
    this.targetType = 'none',
    this.targetId = '',
    this.targetLabel = '',
    this.areaId = '',
    this.sortOrder = 0,
    this.isActive = true,
    this.startDate,
    this.endDate,
    this.updatedAt,
  });

  final String bannerId;
  final String title;
  final String titleHi;
  final String subtitle;
  final String subtitleHi;
  final String badgeText;
  final String imageUrl;
  final String thumbUrl;
  final String placement;
  final String targetType;
  final String targetId;
  final String targetLabel;
  final String areaId;
  final int sortOrder;
  final bool isActive;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? updatedAt;

  factory CdnBannerSummary.fromJson(Map<String, dynamic> map) {
    final rawStart = map['startDate'] as String?;
    final rawEnd = map['endDate'] as String?;
    final rawUpdated = map['updatedAt'] as String?;
    return CdnBannerSummary(
      bannerId: (map['bannerId'] as String? ?? '').trim(),
      title: (map['title'] as String? ?? '').trim(),
      titleHi: (map['titleHi'] as String? ?? '').trim(),
      subtitle: (map['subtitle'] as String? ?? '').trim(),
      subtitleHi: (map['subtitleHi'] as String? ?? '').trim(),
      badgeText: (map['badgeText'] as String? ?? '').trim(),
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      thumbUrl: (map['thumbUrl'] as String? ?? '').trim(),
      placement: (map['placement'] as String? ?? 'home_hero').trim(),
      targetType: (map['targetType'] as String? ?? 'none').trim(),
      targetId: (map['targetId'] as String? ?? '').trim(),
      targetLabel: (map['targetLabel'] as String? ?? '').trim(),
      areaId: (map['areaId'] as String? ?? '').trim(),
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: map['isActive'] as bool? ?? true,
      startDate: rawStart != null ? DateTime.tryParse(rawStart) : null,
      endDate: rawEnd != null ? DateTime.tryParse(rawEnd) : null,
      updatedAt: rawUpdated != null ? DateTime.tryParse(rawUpdated) : null,
    );
  }

  AdBanner toAdBanner(CdnCatalogRepository cdn) {
    final resolvedImage = cdn.resolveUrl(
      imageUrl.isNotEmpty ? imageUrl : thumbUrl,
    );
    return AdBanner(
      bannerId: bannerId,
      title: title,
      titleHi: titleHi,
      subtitle: subtitle,
      subtitleHi: subtitleHi,
      badgeText: badgeText,
      imageUrl: resolvedImage,
      placement: BannerPlacement.fromString(placement),
      targetType: BannerTargetType.fromString(targetType),
      targetId: targetId,
      targetLabel: targetLabel,
      areaId: areaId,
      sortOrder: sortOrder,
      isActive: isActive,
      startDate: startDate,
      endDate: endDate,
      updatedAt: updatedAt,
    );
  }
}

/// Offline-first static JSON repository reading from Cloudflare Pages.
///
/// Zero Firestore reads on the customer path:
/// - Areas list & area shops: cached locally for 24 hours.
/// - Shop catalogs (products): cached locally for 3 hours.
/// - If network/Cloudflare fails or device is offline, ALWAYS returns the last
///   cached snapshot (`isStaleFallback: true`) instead of showing an empty screen.
class CdnCatalogRepository {
  CdnCatalogRepository({
    required String baseUrl,
    http.Client? httpClient,
    Duration areasCacheTtl = const Duration(hours: 24),
    Duration catalogsCacheTtl = const Duration(hours: 3),
    Duration requestTimeout = const Duration(seconds: 10),
    DateTime Function()? clock,
  })  : _baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
        _client = httpClient ?? http.Client(),
        _areasTtl = areasCacheTtl,
        _catalogsTtl = catalogsCacheTtl,
        _timeout = requestTimeout,
        _now = clock ?? DateTime.now;

  final String _baseUrl;
  final http.Client _client;
  final Duration _areasTtl;
  final Duration _catalogsTtl;
  final Duration _timeout;
  final DateTime Function() _now;

  DateTime? _lastManifestCheckAt;
  Future<bool>? _inFlightManifestCheck;

  static const String _keyManifestVersion = 'nb_cdn_manifest_version_v1';
  static const String _keyAreasList = 'nb_cdn_areas_list_v1';
  static const String _keyCategories = 'nb_cdn_categories_v1';
  static const String _keyBanners = 'nb_cdn_banners_v1';
  static const String _keyDailySpotlight = 'nb_cdn_daily_spotlight_v1';
  static const String _keyBazaarFeed = 'nb_cdn_bazaar_feed_v1';
  static String _keyAreaShops(String areaId) => 'nb_cdn_area_${areaId}_v1';
  static String _keyCatalog(String shopId) => 'nb_cdn_catalog_${shopId}_v1';

  /// Checks `/data/manifest.json` (throttled & deduplicated) and invalidates cached
  /// JSON timestamps whenever the CDN `version` hash changes so new products,
  /// categories, banners, and photos appear immediately after a CDN sync.
  Future<bool> syncWithManifest({
    Duration minCheckInterval = const Duration(seconds: 30),
    bool force = false,
  }) {
    if (_baseUrl.isEmpty) return Future<bool>.value(false);
    if (!force && _inFlightManifestCheck != null) {
      return _inFlightManifestCheck!;
    }
    final now = _now();
    if (!force &&
        _lastManifestCheckAt != null &&
        now.difference(_lastManifestCheckAt!) < minCheckInterval) {
      return Future<bool>.value(false);
    }
    final future = _runManifestCheck().whenComplete(() {
      _inFlightManifestCheck = null;
    });
    _inFlightManifestCheck = future;
    return future;
  }

  Future<bool> _runManifestCheck() async {
    try {
      final uri = Uri.parse('$_baseUrl/data/manifest.json');
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return false;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return false;
      final version = (decoded['version'] as String? ?? '').trim();
      if (version.isEmpty) return false;
      final prefs = await SharedPreferences.getInstance();
      final prevVersion = prefs.getString(_keyManifestVersion);
      if (prevVersion != version) {
        await invalidateFreshness();
        await prefs.setString(_keyManifestVersion, version);
        return prevVersion != null;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _lastManifestCheckAt = _now();
    }
  }

  String resolveUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }
    if (_baseUrl.isEmpty) return trimmed;
    return trimmed.startsWith('/') ? '$_baseUrl$trimmed' : '$_baseUrl/$trimmed';
  }

  Future<CdnFetchResult<List<CdnAreaSummary>>> fetchAreas({
    bool forceRefresh = false,
  }) {
    return _fetchCachedJsonList<CdnAreaSummary>(
      cacheKey: _keyAreasList,
      path: '/data/areas_list.json',
      listKey: 'areas',
      ttl: _areasTtl,
      forceRefresh: forceRefresh,
      parser: CdnAreaSummary.fromJson,
    );
  }

  Future<CdnFetchResult<List<CdnCategorySummary>>> fetchCategories({
    bool forceRefresh = false,
  }) {
    return _fetchCachedJsonList<CdnCategorySummary>(
      cacheKey: _keyCategories,
      path: '/data/categories.json',
      listKey: 'categories',
      ttl: _catalogsTtl,
      forceRefresh: forceRefresh,
      parser: CdnCategorySummary.fromJson,
    );
  }

  Future<CdnFetchResult<List<CdnBannerSummary>>> fetchBanners({
    bool forceRefresh = false,
  }) {
    return _fetchCachedJsonList<CdnBannerSummary>(
      cacheKey: _keyBanners,
      path: '/data/banners.json',
      listKey: 'banners',
      ttl: _catalogsTtl,
      forceRefresh: forceRefresh,
      parser: CdnBannerSummary.fromJson,
    );
  }

  static final RegExp _safeIdRe = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  Future<CdnFetchResult<List<CdnShopSummary>>> fetchAreaShops(
    String areaId, {
    bool forceRefresh = false,
  }) {
    final cleanId = areaId.trim();
    if (!_safeIdRe.hasMatch(cleanId)) {
      return Future.value(
        const CdnFetchResult<List<CdnShopSummary>>(
          data: [],
          isFromCache: false,
          isStaleFallback: false,
          errorMessage: 'Invalid areaId format.',
        ),
      );
    }
    return _fetchCachedJsonList<CdnShopSummary>(
      cacheKey: _keyAreaShops(cleanId),
      path: '/data/areas/$cleanId.json',
      listKey: 'shops',
      ttl: _areasTtl,
      forceRefresh: forceRefresh,
      parser: CdnShopSummary.fromJson,
    );
  }

  Future<CdnFetchResult<List<CdnProductSummary>>> fetchShopCatalog(
    String shopId, {
    bool forceRefresh = false,
  }) {
    final cleanId = shopId.trim();
    if (!_safeIdRe.hasMatch(cleanId)) {
      return Future.value(
        const CdnFetchResult<List<CdnProductSummary>>(
          data: [],
          isFromCache: false,
          isStaleFallback: false,
          errorMessage: 'Invalid shopId format.',
        ),
      );
    }
    return _fetchCachedJsonList<CdnProductSummary>(
      cacheKey: _keyCatalog(cleanId),
      path: '/data/catalogs/$cleanId.json',
      listKey: 'products',
      ttl: _catalogsTtl,
      forceRefresh: forceRefresh,
      parser: CdnProductSummary.fromJson,
    );
  }

  Future<CdnFetchResult<DailySpotlight>> fetchDailySpotlight({
    bool forceRefresh = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cachedRaw = prefs.getString(_keyDailySpotlight);
    final cachedAtMs = prefs.getInt('${_keyDailySpotlight}_ts');
    final cachedAt = cachedAtMs != null
        ? DateTime.fromMillisecondsSinceEpoch(cachedAtMs)
        : null;

    DailySpotlight? decodeSpotlight(String raw) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) return null;
        final spot = DailySpotlight.fromMap(decoded);
        return spot.copyWith(
          shopOfTheDay: spot.shopOfTheDay.copyWith(
            imageUrl: resolveUrl(spot.shopOfTheDay.imageUrl),
          ),
          productOfTheDay: spot.productOfTheDay.copyWith(
            imageUrl: resolveUrl(spot.productOfTheDay.imageUrl),
          ),
        );
      } catch (_) {
        return null;
      }
    }

    final cached = cachedRaw != null ? decodeSpotlight(cachedRaw) : null;
    if (!forceRefresh && cached != null && cachedAt != null) {
      if (_now().difference(cachedAt) < _catalogsTtl) {
        return CdnFetchResult<DailySpotlight>(
          data: cached,
          isFromCache: true,
          isStaleFallback: false,
          cachedAt: cachedAt,
        );
      }
    }

    try {
      if (_baseUrl.isEmpty) {
        throw StateError('CDN base URL is not configured.');
      }
      final uri = Uri.parse('$_baseUrl/data/daily_spotlight.json');
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}', uri);
      }
      final bodyText = utf8.decode(response.bodyBytes);
      final parsed = decodeSpotlight(bodyText);
      if (parsed == null) {
        throw const FormatException('Invalid daily_spotlight JSON payload.');
      }
      final now = _now();
      await prefs.setString(_keyDailySpotlight, bodyText);
      await prefs.setInt('${_keyDailySpotlight}_ts', now.millisecondsSinceEpoch);
      return CdnFetchResult<DailySpotlight>(
        data: parsed,
        isFromCache: false,
        isStaleFallback: false,
        cachedAt: now,
      );
    } catch (err) {
      if (cached != null) {
        return CdnFetchResult<DailySpotlight>(
          data: cached,
          isFromCache: true,
          isStaleFallback: true,
          cachedAt: cachedAt,
          errorMessage: err.toString(),
        );
      }
      return CdnFetchResult<DailySpotlight>(
        data: const DailySpotlight(),
        isFromCache: false,
        isStaleFallback: false,
        errorMessage: err.toString(),
      );
    }
  }

  Future<CdnFetchResult<List<BazaarFeedItem>>> fetchBazaarFeed({
    bool forceRefresh = false,
  }) {
    return _fetchCachedJsonList<BazaarFeedItem>(
      cacheKey: _keyBazaarFeed,
      path: '/data/bazaar_feed.json',
      listKey: 'items',
      ttl: _catalogsTtl,
      forceRefresh: forceRefresh,
      parser: (map) {
        final item = BazaarFeedItem.fromMap(map);
        final preferredImg = (map['thumbUrl'] as String? ?? '').trim().isNotEmpty
            ? (map['thumbUrl'] as String).trim()
            : item.imageUrl;
        return item.copyWith(imageUrl: resolveUrl(preferredImg));
      },
    );
  }

  /// Marks cached TTL timestamps stale while preserving payloads as offline fallback.
  Future<void> invalidateFreshness() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      if ((key.startsWith('nb_cdn_') && key.endsWith('_ts')) ||
          key == 'nb_ui_controls_ts_v1') {
        await prefs.remove(key);
      }
    }
  }

  /// Pure local search on already-cached shops (0 network / Firestore calls).
  List<CdnShopSummary> searchShopsLocally(
    List<CdnShopSummary> shops,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return shops;
    return shops.where((s) {
      return s.name.toLowerCase().contains(q) ||
          s.nameHi.toLowerCase().contains(q) ||
          s.address.toLowerCase().contains(q) ||
          s.categoryName.toLowerCase().contains(q) ||
          s.areaName.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  /// Pure local search on already-cached products (0 network / Firestore calls).
  List<CdnProductSummary> searchProductsLocally(
    List<CdnProductSummary> products,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return products;
    return products.where((p) {
      return p.name.toLowerCase().contains(q) ||
          p.nameHi.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q) ||
          p.categoryId.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  Future<CdnFetchResult<List<T>>> _fetchCachedJsonList<T>({
    required String cacheKey,
    required String path,
    required String listKey,
    required Duration ttl,
    required bool forceRefresh,
    required T Function(Map<String, dynamic>) parser,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cachedRaw = prefs.getString(cacheKey);
    final cachedAtMs = prefs.getInt('${cacheKey}_ts');
    final cachedAt = cachedAtMs != null
        ? DateTime.fromMillisecondsSinceEpoch(cachedAtMs)
        : null;

    List<T>? decodePayload(String raw) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) return null;
        final items = decoded[listKey];
        if (items is! List) return const [];
        return items
            .whereType<Map<String, dynamic>>()
            .map(parser)
            .toList(growable: false);
      } catch (_) {
        return null;
      }
    }

    final cachedList = cachedRaw != null ? decodePayload(cachedRaw) : null;

    // 1. Return fresh cache without hitting network.
    if (!forceRefresh && cachedList != null && cachedAt != null) {
      if (_now().difference(cachedAt) < ttl) {
        return CdnFetchResult<List<T>>(
          data: cachedList,
          isFromCache: true,
          isStaleFallback: false,
          cachedAt: cachedAt,
        );
      }
    }

    // 2. Fetch fresh JSON from Cloudflare Pages.
    try {
      if (_baseUrl.isEmpty) {
        throw StateError('CDN base URL is not configured.');
      }
      final uri = Uri.parse('$_baseUrl$path');
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}', uri);
      }
      final bodyText = utf8.decode(response.bodyBytes);
      final parsed = decodePayload(bodyText);
      if (parsed == null) {
        throw const FormatException('Invalid CDN JSON payload.');
      }
      final now = _now();
      await prefs.setString(cacheKey, bodyText);
      await prefs.setInt('${cacheKey}_ts', now.millisecondsSinceEpoch);
      return CdnFetchResult<List<T>>(
        data: parsed,
        isFromCache: false,
        isStaleFallback: false,
        cachedAt: now,
      );
    } catch (err) {
      // 3. Offline / Cloudflare error -> ALWAYS return stale cache instead of empty screen!
      if (cachedList != null) {
        return CdnFetchResult<List<T>>(
          data: cachedList,
          isFromCache: true,
          isStaleFallback: true,
          cachedAt: cachedAt,
          errorMessage: err.toString(),
        );
      }
      return CdnFetchResult<List<T>>(
        data: const [],
        isFromCache: false,
        isStaleFallback: false,
        errorMessage: err.toString(),
      );
    }
  }
}
