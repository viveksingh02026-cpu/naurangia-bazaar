import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class AppSettings {
  const AppSettings({
    this.marketName = AppConfig.brandName,
    this.tagline = AppConfig.brandTagline,
    this.supportPhone = '',
    this.supportWhatsapp = '',
    this.noticeBannerEn = '',
    this.noticeBannerHi = '',
    this.maintenanceMode = false,
    this.updatedAt,
  });

  final String marketName;
  final String tagline;
  final String supportPhone;
  final String supportWhatsapp;
  final String noticeBannerEn;
  final String noticeBannerHi;
  final bool maintenanceMode;
  final DateTime? updatedAt;

  String localizedNotice(String languageCode) {
    if (languageCode == 'hi' && noticeBannerHi.trim().isNotEmpty) {
      return noticeBannerHi.trim();
    }
    return noticeBannerEn.trim();
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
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
      noticeBannerEn: (map['noticeBannerEn'] as String? ?? '').trim(),
      noticeBannerHi: (map['noticeBannerHi'] as String? ?? '').trim(),
      maintenanceMode: parseBool(map['maintenanceMode'], fallback: false),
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
      'noticeBannerEn': noticeBannerEn,
      'noticeBannerHi': noticeBannerHi,
      'maintenanceMode': maintenanceMode,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  AppSettings copyWith({
    String? marketName,
    String? tagline,
    String? supportPhone,
    String? supportWhatsapp,
    String? noticeBannerEn,
    String? noticeBannerHi,
    bool? maintenanceMode,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      marketName: marketName ?? this.marketName,
      tagline: tagline ?? this.tagline,
      supportPhone: supportPhone ?? this.supportPhone,
      supportWhatsapp: supportWhatsapp ?? this.supportWhatsapp,
      noticeBannerEn: noticeBannerEn ?? this.noticeBannerEn,
      noticeBannerHi: noticeBannerHi ?? this.noticeBannerHi,
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
