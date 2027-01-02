import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/shopping_list_item.dart';

class GlobalSystemControls {
  const GlobalSystemControls({
    this.maintenanceModeTarget = 'none',
    this.maintenanceMessage =
        'Naurangia Bazaar is undergoing scheduled maintenance. Please check back shortly.',
    this.forceUpdateEnabled = false,
    this.minAppVersion = '1.0.0',
    this.forceUpdateMessage =
        'A newer version of Naurangia Bazaar is available. Please update the app to continue.',
    this.announcementEnabled = false,
    this.announcementText = '',
    this.googleSignInEnabled = true,
    this.phoneOtpEnabled = false,
    this.minOrderAmount = AppDeliveryConfig.defaultMinOrderAmount,
    this.deliveryFee = AppDeliveryConfig.defaultDeliveryFee,
    this.adminUpiId = '',
    this.adminUpiName = 'Naurangia Bazaar',
    this.adminUpiQrUrl = '',
  });

  /// `'none' | 'all' | 'customers' | 'sellers'`
  final String maintenanceModeTarget;
  final String maintenanceMessage;
  final bool forceUpdateEnabled;
  final String minAppVersion;
  final String forceUpdateMessage;
  final bool announcementEnabled;
  final String announcementText;
  final bool googleSignInEnabled;
  final bool phoneOtpEnabled;
  final double minOrderAmount;
  final double deliveryFee;
  final String adminUpiId;
  final String adminUpiName;
  final String adminUpiQrUrl;

  bool isMaintenanceBlockedForRole({required bool isSeller, required bool isAdmin}) {
    if (isAdmin) return false;
    switch (maintenanceModeTarget) {
      case 'all':
        return true;
      case 'sellers':
        return isSeller;
      case 'customers':
        return !isSeller;
      default:
        return false;
    }
  }

  bool requiresForceUpdate(String currentVersion) {
    if (!forceUpdateEnabled) return false;
    List<int> parseParts(String v) => v
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    final cur = parseParts(currentVersion);
    final req = parseParts(minAppVersion);
    final len = cur.length > req.length ? cur.length : req.length;
    for (var i = 0; i < len; i++) {
      final a = i < cur.length ? cur[i] : 0;
      final b = i < req.length ? req[i] : 0;
      if (a < b) return true;
      if (a > b) return false;
    }
    return false;
  }

  factory GlobalSystemControls.fromMap(Map<String, dynamic> map) {
    final rawTarget =
        (map['maintenanceModeTarget'] as String? ?? 'none').trim().toLowerCase();
    final target = (rawTarget == 'all' ||
            rawTarget == 'customers' ||
            rawTarget == 'sellers')
        ? rawTarget
        : 'none';
    return GlobalSystemControls(
      maintenanceModeTarget: target,
      maintenanceMessage: (map['maintenanceMessage'] as String?)?.trim().isNotEmpty == true
          ? (map['maintenanceMessage'] as String).trim()
          : 'Naurangia Bazaar is undergoing scheduled maintenance. Please check back shortly.',
      forceUpdateEnabled: parseBool(map['forceUpdateEnabled'], fallback: false),
      minAppVersion: (map['minAppVersion'] as String?)?.trim().isNotEmpty == true
          ? (map['minAppVersion'] as String).trim()
          : '1.0.0',
      forceUpdateMessage: (map['forceUpdateMessage'] as String?)?.trim().isNotEmpty == true
          ? (map['forceUpdateMessage'] as String).trim()
          : 'A newer version of Naurangia Bazaar is available. Please update the app to continue.',
      announcementEnabled: parseBool(map['announcementEnabled'], fallback: false),
      announcementText: (map['announcementText'] as String? ?? '').trim(),
      googleSignInEnabled: parseBool(map['googleSignInEnabled'], fallback: true),
      phoneOtpEnabled: parseBool(map['phoneOtpEnabled'], fallback: false),
      minOrderAmount: parseDouble(
        map['minOrderAmount'],
        fallback: AppDeliveryConfig.defaultMinOrderAmount,
      ),
      deliveryFee: parseDouble(
        map['deliveryFee'],
        fallback: AppDeliveryConfig.defaultDeliveryFee,
      ),
      adminUpiId: (map['adminUpiId'] as String? ?? '').trim(),
      adminUpiName: (map['adminUpiName'] as String?)?.trim().isNotEmpty == true
          ? (map['adminUpiName'] as String).trim()
          : 'Naurangia Bazaar',
      adminUpiQrUrl: (map['adminUpiQrUrl'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'maintenanceModeTarget': maintenanceModeTarget,
        'maintenanceMessage': maintenanceMessage,
        'forceUpdateEnabled': forceUpdateEnabled,
        'minAppVersion': minAppVersion,
        'forceUpdateMessage': forceUpdateMessage,
        'announcementEnabled': announcementEnabled,
        'announcementText': announcementText,
        'googleSignInEnabled': googleSignInEnabled,
        'phoneOtpEnabled': phoneOtpEnabled,
        'minOrderAmount': minOrderAmount,
        'deliveryFee': deliveryFee,
        'adminUpiId': adminUpiId.trim(),
        'adminUpiName': adminUpiName.trim().isNotEmpty
            ? adminUpiName.trim()
            : 'Naurangia Bazaar',
        'adminUpiQrUrl': adminUpiQrUrl.trim(),
      };

  GlobalSystemControls copyWith({
    String? maintenanceModeTarget,
    String? maintenanceMessage,
    bool? forceUpdateEnabled,
    String? minAppVersion,
    String? forceUpdateMessage,
    bool? announcementEnabled,
    String? announcementText,
    bool? googleSignInEnabled,
    bool? phoneOtpEnabled,
    double? minOrderAmount,
    double? deliveryFee,
    String? adminUpiId,
    String? adminUpiName,
    String? adminUpiQrUrl,
  }) {
    return GlobalSystemControls(
      maintenanceModeTarget:
          maintenanceModeTarget ?? this.maintenanceModeTarget,
      maintenanceMessage: maintenanceMessage ?? this.maintenanceMessage,
      forceUpdateEnabled: forceUpdateEnabled ?? this.forceUpdateEnabled,
      minAppVersion: minAppVersion ?? this.minAppVersion,
      forceUpdateMessage: forceUpdateMessage ?? this.forceUpdateMessage,
      announcementEnabled: announcementEnabled ?? this.announcementEnabled,
      announcementText: announcementText ?? this.announcementText,
      googleSignInEnabled: googleSignInEnabled ?? this.googleSignInEnabled,
      phoneOtpEnabled: phoneOtpEnabled ?? this.phoneOtpEnabled,
      minOrderAmount: minOrderAmount ?? this.minOrderAmount,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      adminUpiId: adminUpiId ?? this.adminUpiId,
      adminUpiName: adminUpiName ?? this.adminUpiName,
      adminUpiQrUrl: adminUpiQrUrl ?? this.adminUpiQrUrl,
    );
  }
}

class CustomerUiControls {
  const CustomerUiControls({
    this.showPromoBanners = true,
    this.showDefaultHeroBanner = true,
    this.showSellerUpgradeBanner = true,
    this.sellerUpgradeBannerTitle = '',
    this.sellerUpgradeBannerSubtitle = '',
    this.showCategories = true,
    this.showSpotlight = true,
    this.showSellerStories = true,
    this.showLocalUpdates = true,
    this.showPriceComparison = true,
    this.showDeliveryCountdown = true,
    this.showHelpChatFab = true,
    this.enableCartCheckout = true,
    this.enableCod = true,
    this.enableUpi = true,
    this.enableOrderPlacement = true,
    this.enableReviews = true,
    this.enableAreaSwitcher = true,
    this.homeSectionOrder = defaultHomeSectionOrder,
    this.disabledNotices = const <String, String>{},
  });

  static const List<String> defaultHomeSectionOrder = <String>[
    'banners',
    'categories',
    'spotlight',
    'stories',
    'updates',
    'shops',
  ];

  final bool showPromoBanners;
  final bool showDefaultHeroBanner;
  final bool showSellerUpgradeBanner;
  final String sellerUpgradeBannerTitle;
  final String sellerUpgradeBannerSubtitle;
  final bool showCategories;
  final bool showSpotlight;
  final bool showSellerStories;
  final bool showLocalUpdates;
  final bool showPriceComparison;
  final bool showDeliveryCountdown;
  final bool showHelpChatFab;
  final bool enableCartCheckout;
  final bool enableCod;
  final bool enableUpi;
  final bool enableOrderPlacement;
  final bool enableReviews;
  final bool enableAreaSwitcher;
  final List<String> homeSectionOrder;
  final Map<String, String> disabledNotices;

  String noticeFor(String featureKey, String fallback) {
    final custom = disabledNotices[featureKey]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : fallback;
  }

  bool isFeatureEnabled(String featureKey) {
    switch (featureKey) {
      case 'customer.banners':
        return showPromoBanners;
      case 'customer.hero_banner':
        return showDefaultHeroBanner;
      case 'customer.seller_upgrade_banner':
        return showSellerUpgradeBanner;
      case 'customer.categories':
        return showCategories;
      case 'customer.spotlight':
        return showSpotlight;
      case 'customer.stories':
        return showSellerStories;
      case 'customer.updates':
        return showLocalUpdates;
      case 'customer.compare':
        return showPriceComparison;
      case 'customer.countdown':
        return showDeliveryCountdown;
      case 'customer.help_fab':
        return showHelpChatFab;
      case 'customer.cart_checkout':
        return enableCartCheckout;
      case 'customer.cod':
        return enableCod;
      case 'customer.upi':
        return enableUpi;
      case 'customer.order_placement':
        return enableOrderPlacement;
      case 'customer.reviews':
        return enableReviews;
      case 'customer.area_switcher':
        return enableAreaSwitcher;
      default:
        return true;
    }
  }

  factory CustomerUiControls.fromMap(Map<String, dynamic> map) {
    final rawOrder =
        (map['homeSectionOrder'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => defaultHomeSectionOrder.contains(e))
            .toList();
    final mergedOrder = <String>[
      ...rawOrder,
      for (final s in defaultHomeSectionOrder)
        if (!rawOrder.contains(s)) s,
    ];
    final notices = <String, String>{};
    if (map['disabledNotices'] is Map) {
      (map['disabledNotices'] as Map).forEach((k, v) {
        if (k is String && v is String && v.trim().isNotEmpty) {
          notices[k.trim()] = v.trim();
        }
      });
    }
    return CustomerUiControls(
      showPromoBanners: parseBool(map['showPromoBanners'], fallback: true),
      showDefaultHeroBanner:
          parseBool(map['showDefaultHeroBanner'], fallback: true),
      showSellerUpgradeBanner:
          parseBool(map['showSellerUpgradeBanner'], fallback: true),
      sellerUpgradeBannerTitle:
          (map['sellerUpgradeBannerTitle'] as String? ?? '').trim(),
      sellerUpgradeBannerSubtitle:
          (map['sellerUpgradeBannerSubtitle'] as String? ?? '').trim(),
      showCategories: parseBool(map['showCategories'], fallback: true),
      showSpotlight: parseBool(map['showSpotlight'], fallback: true),
      showSellerStories: parseBool(map['showSellerStories'], fallback: true),
      showLocalUpdates: parseBool(map['showLocalUpdates'], fallback: true),
      showPriceComparison: parseBool(map['showPriceComparison'], fallback: true),
      showDeliveryCountdown:
          parseBool(map['showDeliveryCountdown'], fallback: true),
      showHelpChatFab: parseBool(map['showHelpChatFab'], fallback: true),
      enableCartCheckout: parseBool(map['enableCartCheckout'], fallback: true),
      enableCod: parseBool(map['enableCod'], fallback: true),
      enableUpi: parseBool(map['enableUpi'], fallback: true),
      enableOrderPlacement:
          parseBool(map['enableOrderPlacement'], fallback: true),
      enableReviews: parseBool(map['enableReviews'], fallback: true),
      enableAreaSwitcher: parseBool(map['enableAreaSwitcher'], fallback: true),
      homeSectionOrder: mergedOrder,
      disabledNotices: notices,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'showPromoBanners': showPromoBanners,
        'showDefaultHeroBanner': showDefaultHeroBanner,
        'showSellerUpgradeBanner': showSellerUpgradeBanner,
        'sellerUpgradeBannerTitle': sellerUpgradeBannerTitle,
        'sellerUpgradeBannerSubtitle': sellerUpgradeBannerSubtitle,
        'showCategories': showCategories,
        'showSpotlight': showSpotlight,
        'showSellerStories': showSellerStories,
        'showLocalUpdates': showLocalUpdates,
        'showPriceComparison': showPriceComparison,
        'showDeliveryCountdown': showDeliveryCountdown,
        'showHelpChatFab': showHelpChatFab,
        'enableCartCheckout': enableCartCheckout,
        'enableCod': enableCod,
        'enableUpi': enableUpi,
        'enableOrderPlacement': enableOrderPlacement,
        'enableReviews': enableReviews,
        'enableAreaSwitcher': enableAreaSwitcher,
        'homeSectionOrder': homeSectionOrder,
        'disabledNotices': disabledNotices,
      };

  CustomerUiControls copyWith({
    bool? showPromoBanners,
    bool? showDefaultHeroBanner,
    bool? showSellerUpgradeBanner,
    String? sellerUpgradeBannerTitle,
    String? sellerUpgradeBannerSubtitle,
    bool? showCategories,
    bool? showSpotlight,
    bool? showSellerStories,
    bool? showLocalUpdates,
    bool? showPriceComparison,
    bool? showDeliveryCountdown,
    bool? showHelpChatFab,
    bool? enableCartCheckout,
    bool? enableCod,
    bool? enableUpi,
    bool? enableOrderPlacement,
    bool? enableReviews,
    bool? enableAreaSwitcher,
    List<String>? homeSectionOrder,
    Map<String, String>? disabledNotices,
  }) {
    return CustomerUiControls(
      showPromoBanners: showPromoBanners ?? this.showPromoBanners,
      showDefaultHeroBanner:
          showDefaultHeroBanner ?? this.showDefaultHeroBanner,
      showSellerUpgradeBanner:
          showSellerUpgradeBanner ?? this.showSellerUpgradeBanner,
      sellerUpgradeBannerTitle:
          sellerUpgradeBannerTitle ?? this.sellerUpgradeBannerTitle,
      sellerUpgradeBannerSubtitle:
          sellerUpgradeBannerSubtitle ?? this.sellerUpgradeBannerSubtitle,
      showCategories: showCategories ?? this.showCategories,
      showSpotlight: showSpotlight ?? this.showSpotlight,
      showSellerStories: showSellerStories ?? this.showSellerStories,
      showLocalUpdates: showLocalUpdates ?? this.showLocalUpdates,
      showPriceComparison: showPriceComparison ?? this.showPriceComparison,
      showDeliveryCountdown:
          showDeliveryCountdown ?? this.showDeliveryCountdown,
      showHelpChatFab: showHelpChatFab ?? this.showHelpChatFab,
      enableCartCheckout: enableCartCheckout ?? this.enableCartCheckout,
      enableCod: enableCod ?? this.enableCod,
      enableUpi: enableUpi ?? this.enableUpi,
      enableOrderPlacement: enableOrderPlacement ?? this.enableOrderPlacement,
      enableReviews: enableReviews ?? this.enableReviews,
      enableAreaSwitcher: enableAreaSwitcher ?? this.enableAreaSwitcher,
      homeSectionOrder: homeSectionOrder ?? this.homeSectionOrder,
      disabledNotices: disabledNotices ?? this.disabledNotices,
    );
  }
}

class SellerUiControls {
  const SellerUiControls({
    this.showKpis = true,
    this.allowAddEditProducts = true,
    this.allowOrders = true,
    this.allowUpiQrSettings = true,
    this.allowSalesReports = true,
    this.allowSellerStories = true,
    this.allowReviewReplies = true,
    this.allowPriceStockEdit = true,
    this.allowNewSellerRegistrations = true,
    this.autoApproveProducts = false,
    this.showAiAssist = true,
    this.disabledNotices = const <String, String>{},
  });

  final bool showKpis;
  final bool allowAddEditProducts;
  final bool allowOrders;
  final bool allowUpiQrSettings;
  final bool allowSalesReports;
  final bool allowSellerStories;
  final bool allowReviewReplies;
  final bool allowPriceStockEdit;
  final bool allowNewSellerRegistrations;
  final bool autoApproveProducts;
  final bool showAiAssist;
  final Map<String, String> disabledNotices;

  String noticeFor(String featureKey, String fallback) {
    final custom = disabledNotices[featureKey]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : fallback;
  }

  bool isFeatureEnabled(String featureKey) {
    switch (featureKey) {
      case 'seller.kpis':
        return showKpis;
      case 'seller.add_edit_products':
        return allowAddEditProducts;
      case 'seller.orders':
        return allowOrders;
      case 'seller.upi_qr':
        return allowUpiQrSettings;
      case 'seller.sales_reports':
        return allowSalesReports;
      case 'seller.stories':
        return allowSellerStories;
      case 'seller.review_replies':
        return allowReviewReplies;
      case 'seller.price_stock_edit':
        return allowPriceStockEdit;
      case 'seller.registrations':
        return allowNewSellerRegistrations;
      case 'seller.auto_approve_products':
        return autoApproveProducts;
      case 'seller.ai_assist':
        return showAiAssist;
      default:
        return true;
    }
  }

  factory SellerUiControls.fromMap(Map<String, dynamic> map) {
    final notices = <String, String>{};
    if (map['disabledNotices'] is Map) {
      (map['disabledNotices'] as Map).forEach((k, v) {
        if (k is String && v is String && v.trim().isNotEmpty) {
          notices[k.trim()] = v.trim();
        }
      });
    }
    return SellerUiControls(
      showKpis: parseBool(map['showKpis'], fallback: true),
      allowAddEditProducts:
          parseBool(map['allowAddEditProducts'], fallback: true),
      allowOrders: parseBool(map['allowOrders'], fallback: true),
      allowUpiQrSettings: parseBool(map['allowUpiQrSettings'], fallback: true),
      allowSalesReports: parseBool(map['allowSalesReports'], fallback: true),
      allowSellerStories: parseBool(map['allowSellerStories'], fallback: true),
      allowReviewReplies: parseBool(map['allowReviewReplies'], fallback: true),
      allowPriceStockEdit: parseBool(map['allowPriceStockEdit'], fallback: true),
      allowNewSellerRegistrations:
          parseBool(map['allowNewSellerRegistrations'], fallback: true),
      autoApproveProducts:
          parseBool(map['autoApproveProducts'], fallback: false),
      showAiAssist: parseBool(map['showAiAssist'], fallback: true),
      disabledNotices: notices,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'showKpis': showKpis,
        'allowAddEditProducts': allowAddEditProducts,
        'allowOrders': allowOrders,
        'allowUpiQrSettings': allowUpiQrSettings,
        'allowSalesReports': allowSalesReports,
        'allowSellerStories': allowSellerStories,
        'allowReviewReplies': allowReviewReplies,
        'allowPriceStockEdit': allowPriceStockEdit,
        'allowNewSellerRegistrations': allowNewSellerRegistrations,
        'autoApproveProducts': autoApproveProducts,
        'showAiAssist': showAiAssist,
        'disabledNotices': disabledNotices,
      };

  SellerUiControls copyWith({
    bool? showKpis,
    bool? allowAddEditProducts,
    bool? allowOrders,
    bool? allowUpiQrSettings,
    bool? allowSalesReports,
    bool? allowSellerStories,
    bool? allowReviewReplies,
    bool? allowPriceStockEdit,
    bool? allowNewSellerRegistrations,
    bool? autoApproveProducts,
    bool? showAiAssist,
    Map<String, String>? disabledNotices,
  }) {
    return SellerUiControls(
      showKpis: showKpis ?? this.showKpis,
      allowAddEditProducts:
          allowAddEditProducts ?? this.allowAddEditProducts,
      allowOrders: allowOrders ?? this.allowOrders,
      allowUpiQrSettings: allowUpiQrSettings ?? this.allowUpiQrSettings,
      allowSalesReports: allowSalesReports ?? this.allowSalesReports,
      allowSellerStories: allowSellerStories ?? this.allowSellerStories,
      allowReviewReplies: allowReviewReplies ?? this.allowReviewReplies,
      allowPriceStockEdit: allowPriceStockEdit ?? this.allowPriceStockEdit,
      allowNewSellerRegistrations:
          allowNewSellerRegistrations ?? this.allowNewSellerRegistrations,
      autoApproveProducts: autoApproveProducts ?? this.autoApproveProducts,
      showAiAssist: showAiAssist ?? this.showAiAssist,
      disabledNotices: disabledNotices ?? this.disabledNotices,
    );
  }
}

class AreaUiOverride {
  const AreaUiOverride({
    this.bannerEnabled = true,
    this.deliveryEnabled = true,
    this.ordersEnabled = true,
    this.customNotice = '',
  });

  final bool bannerEnabled;
  final bool deliveryEnabled;
  final bool ordersEnabled;
  final String customNotice;

  factory AreaUiOverride.fromMap(Map<String, dynamic> map) {
    return AreaUiOverride(
      bannerEnabled: parseBool(map['bannerEnabled'], fallback: true),
      deliveryEnabled: parseBool(map['deliveryEnabled'], fallback: true),
      ordersEnabled: parseBool(map['ordersEnabled'], fallback: true),
      customNotice: (map['customNotice'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'bannerEnabled': bannerEnabled,
        'deliveryEnabled': deliveryEnabled,
        'ordersEnabled': ordersEnabled,
        'customNotice': customNotice,
      };

  AreaUiOverride copyWith({
    bool? bannerEnabled,
    bool? deliveryEnabled,
    bool? ordersEnabled,
    String? customNotice,
  }) {
    return AreaUiOverride(
      bannerEnabled: bannerEnabled ?? this.bannerEnabled,
      deliveryEnabled: deliveryEnabled ?? this.deliveryEnabled,
      ordersEnabled: ordersEnabled ?? this.ordersEnabled,
      customNotice: customNotice ?? this.customNotice,
    );
  }
}

class OverridesControls {
  const OverridesControls({
    this.frozenShopIds = const <String>[],
    this.sellerDisabledActions = const <String, List<String>>{},
    this.areaOverrides = const <String, AreaUiOverride>{},
  });

  final List<String> frozenShopIds;
  final Map<String, List<String>> sellerDisabledActions;
  final Map<String, AreaUiOverride> areaOverrides;

  bool isShopFrozen(String? shopId) {
    if (shopId == null || shopId.trim().isEmpty) return false;
    return frozenShopIds.contains(shopId.trim());
  }

  bool isSellerActionDisabled(String? shopId, String actionKey) {
    if (shopId == null || shopId.trim().isEmpty) return false;
    if (isShopFrozen(shopId)) return true;
    final list = sellerDisabledActions[shopId.trim()];
    return list != null && list.contains(actionKey);
  }

  AreaUiOverride overrideForArea(String areaId) {
    return areaOverrides[areaId.trim()] ?? const AreaUiOverride();
  }

  factory OverridesControls.fromMap(Map<String, dynamic> map) {
    final frozen = (map['frozenShopIds'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    final sellerActions = <String, List<String>>{};
    if (map['sellerDisabledActions'] is Map) {
      (map['sellerDisabledActions'] as Map).forEach((k, v) {
        if (k is String && v is List) {
          final items = v
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
          if (items.isNotEmpty) {
            sellerActions[k.trim()] = items;
          }
        }
      });
    }

    final areaMap = <String, AreaUiOverride>{};
    if (map['areaOverrides'] is Map) {
      (map['areaOverrides'] as Map).forEach((k, v) {
        if (k is String && v is Map) {
          areaMap[k.trim()] = AreaUiOverride.fromMap(
            Map<String, dynamic>.from(v),
          );
        }
      });
    }

    return OverridesControls(
      frozenShopIds: frozen,
      sellerDisabledActions: sellerActions,
      areaOverrides: areaMap,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'frozenShopIds': frozenShopIds,
        'sellerDisabledActions': sellerDisabledActions,
        'areaOverrides': <String, dynamic>{
          for (final entry in areaOverrides.entries)
            entry.key: entry.value.toMap(),
        },
      };

  OverridesControls copyWith({
    List<String>? frozenShopIds,
    Map<String, List<String>>? sellerDisabledActions,
    Map<String, AreaUiOverride>? areaOverrides,
  }) {
    return OverridesControls(
      frozenShopIds: frozenShopIds ?? this.frozenShopIds,
      sellerDisabledActions:
          sellerDisabledActions ?? this.sellerDisabledActions,
      areaOverrides: areaOverrides ?? this.areaOverrides,
    );
  }
}

class UiControlsConfig {
  const UiControlsConfig({
    this.configVersion = 1,
    this.updatedByUid = '',
    this.updatedAt,
    this.global = const GlobalSystemControls(),
    this.customer = const CustomerUiControls(),
    this.seller = const SellerUiControls(),
    this.overrides = const OverridesControls(),
  });

  final int configVersion;
  final String updatedByUid;
  final DateTime? updatedAt;
  final GlobalSystemControls global;
  final CustomerUiControls customer;
  final SellerUiControls seller;
  final OverridesControls overrides;

  factory UiControlsConfig.defaults() => const UiControlsConfig();

  bool isFeatureEnabled(
    String featureKey, {
    String? areaId,
    String? shopId,
  }) {
    if (featureKey == 'auth.google') return global.googleSignInEnabled;
    if (featureKey == 'auth.phone_otp') return global.phoneOtpEnabled;

    if (areaId != null && areaId.trim().isNotEmpty) {
      final areaOv = overrides.overrideForArea(areaId);
      if (featureKey == 'customer.banners' && !areaOv.bannerEnabled) {
        return false;
      }
      if (featureKey == 'customer.order_placement' && !areaOv.ordersEnabled) {
        return false;
      }
      if (featureKey == 'customer.countdown' && !areaOv.deliveryEnabled) {
        return false;
      }
    }

    if (shopId != null && shopId.trim().isNotEmpty) {
      if (featureKey.startsWith('seller.') &&
          overrides.isSellerActionDisabled(shopId, featureKey)) {
        return false;
      }
    }

    if (featureKey.startsWith('customer.')) {
      return customer.isFeatureEnabled(featureKey);
    }
    if (featureKey.startsWith('seller.')) {
      return seller.isFeatureEnabled(featureKey);
    }
    return true;
  }

  String noticeFor(String featureKey, {String? areaId, String fallback = ''}) {
    if (areaId != null && areaId.trim().isNotEmpty) {
      final areaOv = overrides.overrideForArea(areaId);
      if (areaOv.customNotice.isNotEmpty) return areaOv.customNotice;
    }
    if (featureKey.startsWith('customer.')) {
      return customer.noticeFor(
        featureKey,
        fallback.isNotEmpty ? fallback : 'This feature is temporarily disabled by Admin.',
      );
    }
    if (featureKey.startsWith('seller.')) {
      return seller.noticeFor(
        featureKey,
        fallback.isNotEmpty ? fallback : 'This seller action is currently disabled by Admin.',
      );
    }
    return fallback;
  }

  factory UiControlsConfig.fromMap(Map<String, dynamic> map) {
    final globalRaw = map['global'] is Map
        ? Map<String, dynamic>.from(map['global'] as Map)
        : const <String, dynamic>{};
    final customerRaw = map['customer'] is Map
        ? Map<String, dynamic>.from(map['customer'] as Map)
        : const <String, dynamic>{};
    final sellerRaw = map['seller'] is Map
        ? Map<String, dynamic>.from(map['seller'] as Map)
        : const <String, dynamic>{};
    final overridesRaw = map['overrides'] is Map
        ? Map<String, dynamic>.from(map['overrides'] as Map)
        : const <String, dynamic>{};
    return UiControlsConfig(
      configVersion: parseInt(map['configVersion'], fallback: 1),
      updatedByUid: (map['updatedByUid'] as String? ?? '').trim(),
      updatedAt: parseFirestoreDate(map['updatedAt']),
      global: GlobalSystemControls.fromMap(globalRaw),
      customer: CustomerUiControls.fromMap(customerRaw),
      seller: SellerUiControls.fromMap(sellerRaw),
      overrides: OverridesControls.fromMap(overridesRaw),
    );
  }

  factory UiControlsConfig.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) return UiControlsConfig.defaults();
    return UiControlsConfig.fromMap(data);
  }

  Map<String, dynamic> toFirestoreMap({required String actorUid}) {
    return <String, dynamic>{
      'configVersion': configVersion,
      'updatedByUid': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
      'global': global.toMap(),
      'customer': customer.toMap(),
      'seller': seller.toMap(),
      'overrides': overrides.toMap(),
    };
  }

  Map<String, dynamic> toJsonMap() {
    return <String, dynamic>{
      'configVersion': configVersion,
      'updatedByUid': updatedByUid,
      'updatedAt': updatedAt?.toIso8601String(),
      'global': global.toMap(),
      'customer': customer.toMap(),
      'seller': seller.toMap(),
      'overrides': overrides.toMap(),
    };
  }

  UiControlsConfig copyWith({
    int? configVersion,
    String? updatedByUid,
    DateTime? updatedAt,
    GlobalSystemControls? global,
    CustomerUiControls? customer,
    SellerUiControls? seller,
    OverridesControls? overrides,
  }) {
    return UiControlsConfig(
      configVersion: configVersion ?? this.configVersion,
      updatedByUid: updatedByUid ?? this.updatedByUid,
      updatedAt: updatedAt ?? this.updatedAt,
      global: global ?? this.global,
      customer: customer ?? this.customer,
      seller: seller ?? this.seller,
      overrides: overrides ?? this.overrides,
    );
  }
}
