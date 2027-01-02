import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/shopping_list_item.dart';

class AppSettings {
  const AppSettings({
    this.marketName = AppConfig.brandName,
    this.tagline = AppConfig.brandTagline,
    this.supportPhone = '',
    this.supportWhatsapp = '',
    this.supportEmail = '',
    this.noticeBannerEn = '',
    this.noticeBannerHi = '',
    this.maintenanceMode = false,
    this.deliveryEnabled = true,
    this.defaultDeliveryMinutes = 45,
    this.minOrderAmount = AppDeliveryConfig.defaultMinOrderAmount,
    this.deliveryFee = AppDeliveryConfig.defaultDeliveryFee,
    this.announcementText = '',
    this.deliverySlots = AppDeliveryConfig.defaultDeliverySlots,
    this.adminUpiId = '',
    this.adminUpiName = 'Naurangia Bazaar',
    this.adminUpiQrUrl = '',
    this.updatedAt,
  });

  final String marketName;
  final String tagline;
  final String supportPhone;
  final String supportWhatsapp;
  final String supportEmail;
  final String noticeBannerEn;
  final String noticeBannerHi;
  final bool maintenanceMode;
  final bool deliveryEnabled;
  final int defaultDeliveryMinutes;
  final double minOrderAmount;
  final double deliveryFee;
  final String announcementText;
  final List<String> deliverySlots;
  final String adminUpiId;
  final String adminUpiName;
  final String adminUpiQrUrl;
  final DateTime? updatedAt;

  String localizedNotice(String languageCode) {
    if (languageCode == 'hi' && noticeBannerHi.trim().isNotEmpty) {
      return noticeBannerHi.trim();
    }
    return noticeBannerEn.trim();
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    final eta = parseInt(map['defaultDeliveryMinutes'], fallback: 45);
    final rawMinOrder = parseDouble(
      map['minOrderAmount'],
      fallback: AppDeliveryConfig.defaultMinOrderAmount,
    );
    final rawFee = parseDouble(
      map['deliveryFee'],
      fallback: AppDeliveryConfig.defaultDeliveryFee,
    );
    final rawSlots = (map['deliverySlots'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    return AppSettings(
      marketName:
          (map['marketName'] as String?)?.trim().isNotEmpty == true
              ? (map['marketName'] as String).trim()
              : AppConfig.brandName,
      tagline:
          (map['tagline'] as String?)?.trim().isNotEmpty == true
              ? (map['tagline'] as String).trim()
              : AppConfig.brandTagline,
      supportPhone: (map['supportPhone'] as String? ?? '').trim(),
      supportWhatsapp: (map['supportWhatsapp'] as String? ?? '').trim(),
      supportEmail: (map['supportEmail'] as String? ?? '').trim(),
      noticeBannerEn: (map['noticeBannerEn'] as String? ?? '').trim(),
      noticeBannerHi: (map['noticeBannerHi'] as String? ?? '').trim(),
      maintenanceMode: parseBool(map['maintenanceMode'], fallback: false),
      deliveryEnabled: parseBool(map['deliveryEnabled'], fallback: true),
      defaultDeliveryMinutes: eta.clamp(15, 240),
      minOrderAmount: rawMinOrder > 0
          ? rawMinOrder
          : AppDeliveryConfig.defaultMinOrderAmount,
      deliveryFee:
          rawFee >= 0 ? rawFee : AppDeliveryConfig.defaultDeliveryFee,
      announcementText: (map['announcementText'] as String? ?? '').trim(),
      deliverySlots: rawSlots.isNotEmpty
          ? rawSlots
          : AppDeliveryConfig.defaultDeliverySlots,
      adminUpiId: (map['adminUpiId'] as String? ?? '').trim(),
      adminUpiName: (map['adminUpiName'] as String?)?.trim().isNotEmpty == true
          ? (map['adminUpiName'] as String).trim()
          : 'Naurangia Bazaar',
      adminUpiQrUrl: (map['adminUpiQrUrl'] as String? ?? '').trim(),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory AppSettings.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AppSettings.fromMap(doc.data() ?? const <String, dynamic>{});
  }

  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'marketName': marketName,
      'tagline': tagline,
      'supportPhone': supportPhone,
      'supportWhatsapp': supportWhatsapp,
      'supportEmail': supportEmail,
      'noticeBannerEn': noticeBannerEn,
      'noticeBannerHi': noticeBannerHi,
      'maintenanceMode': maintenanceMode,
      'deliveryEnabled': deliveryEnabled,
      'defaultDeliveryMinutes': defaultDeliveryMinutes.clamp(15, 240),
      'minOrderAmount': minOrderAmount,
      'deliveryFee': deliveryFee,
      'announcementText': announcementText,
      'deliverySlots': deliverySlots,
      'adminUpiId': adminUpiId.trim(),
      'adminUpiName': adminUpiName.trim().isNotEmpty
          ? adminUpiName.trim()
          : 'Naurangia Bazaar',
      'adminUpiQrUrl': adminUpiQrUrl.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  AppSettings copyWith({
    String? marketName,
    String? tagline,
    String? supportPhone,
    String? supportWhatsapp,
    String? supportEmail,
    String? noticeBannerEn,
    String? noticeBannerHi,
    bool? maintenanceMode,
    bool? deliveryEnabled,
    int? defaultDeliveryMinutes,
    double? minOrderAmount,
    double? deliveryFee,
    String? announcementText,
    List<String>? deliverySlots,
    String? adminUpiId,
    String? adminUpiName,
    String? adminUpiQrUrl,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      marketName: marketName ?? this.marketName,
      tagline: tagline ?? this.tagline,
      supportPhone: supportPhone ?? this.supportPhone,
      supportWhatsapp: supportWhatsapp ?? this.supportWhatsapp,
      supportEmail: supportEmail ?? this.supportEmail,
      noticeBannerEn: noticeBannerEn ?? this.noticeBannerEn,
      noticeBannerHi: noticeBannerHi ?? this.noticeBannerHi,
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      deliveryEnabled: deliveryEnabled ?? this.deliveryEnabled,
      defaultDeliveryMinutes:
          defaultDeliveryMinutes ?? this.defaultDeliveryMinutes,
      minOrderAmount: minOrderAmount ?? this.minOrderAmount,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      announcementText: announcementText ?? this.announcementText,
      deliverySlots: deliverySlots ?? this.deliverySlots,
      adminUpiId: adminUpiId ?? this.adminUpiId,
      adminUpiName: adminUpiName ?? this.adminUpiName,
      adminUpiQrUrl: adminUpiQrUrl ?? this.adminUpiQrUrl,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
