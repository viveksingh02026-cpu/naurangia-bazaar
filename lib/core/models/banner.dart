import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

enum BannerTargetType {
  none('none'),
  category('category'),
  shop('shop'),
  search('search');

  const BannerTargetType(this.value);
  final String value;

  static BannerTargetType fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'category':
          return BannerTargetType.category;
        case 'shop':
          return BannerTargetType.shop;
        case 'search':
          return BannerTargetType.search;
      }
    }
    return BannerTargetType.none;
  }
}

enum BannerPlacement {
  homeHero('home_hero'),
  homePromo('home_promo'),
  tutorialsTop('tutorials_top');

  const BannerPlacement(this.value);
  final String value;

  String get label {
    switch (this) {
      case BannerPlacement.homeHero:
        return 'Home Top Hero Slider';
      case BannerPlacement.homePromo:
        return 'Home Mid-Page Promo';
      case BannerPlacement.tutorialsTop:
        return 'How to Use App Top Banner';
    }
  }

  static BannerPlacement fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'home_promo':
          return BannerPlacement.homePromo;
        case 'tutorials_top':
          return BannerPlacement.tutorialsTop;
        case 'home_hero':
          return BannerPlacement.homeHero;
      }
    }
    return BannerPlacement.homeHero;
  }
}

class AdBanner {
  const AdBanner({
    required this.bannerId,
    required this.title,
    this.titleHi = '',
    this.subtitle = '',
    this.subtitleHi = '',
    this.badgeText = '',
    this.imageUrl = '',
    this.placement = BannerPlacement.homeHero,
    this.targetType = BannerTargetType.none,
    this.targetId = '',
    this.targetLabel = '',
    this.areaId = '',
    this.sortOrder = 0,
    this.isActive = true,
    this.startDate,
    this.endDate,
    this.createdAt,
    this.updatedAt,
  });

  final String bannerId;
  final String title;
  final String titleHi;
  final String subtitle;
  final String subtitleHi;
  final String badgeText;
  final String imageUrl;
  final BannerPlacement placement;
  final BannerTargetType targetType;
  final String targetId;
  final String targetLabel;
  final String areaId;
  final int sortOrder;
  final bool isActive;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String localizedTitle(String languageCode) =>
      (languageCode == 'hi' && titleHi.trim().isNotEmpty)
          ? titleHi.trim()
          : title.trim();

  String localizedSubtitle(String languageCode) =>
      (languageCode == 'hi' && subtitleHi.trim().isNotEmpty)
          ? subtitleHi.trim()
          : subtitle.trim();

  bool isCurrentlyScheduled([DateTime? reference]) {
    if (!isActive) return false;
    final now = reference ?? DateTime.now();
    if (startDate != null && now.isBefore(startDate!)) return false;
    if (endDate != null && now.isAfter(endDate!)) return false;
    return true;
  }

  factory AdBanner.fromMap(Map<String, dynamic> map, {String? documentId}) {
    return AdBanner(
      bannerId: (map['bannerId'] as String?)?.trim().isNotEmpty == true
          ? (map['bannerId'] as String).trim()
          : (documentId ?? ''),
      title: (map['title'] as String? ?? '').trim(),
      titleHi: (map['titleHi'] as String? ?? '').trim(),
      subtitle: (map['subtitle'] as String? ?? '').trim(),
      subtitleHi: (map['subtitleHi'] as String? ?? '').trim(),
      badgeText: (map['badgeText'] as String? ?? '').trim(),
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      placement: BannerPlacement.fromString(map['placement']),
      targetType: BannerTargetType.fromString(map['targetType']),
      targetId: (map['targetId'] as String? ?? '').trim(),
      targetLabel: (map['targetLabel'] as String? ?? '').trim(),
      areaId: (map['areaId'] as String? ?? '').trim(),
      sortOrder: parseInt(map['sortOrder'], fallback: 0),
      isActive: parseBool(map['isActive'], fallback: true),
      startDate: parseFirestoreDate(map['startDate']),
      endDate: parseFirestoreDate(map['endDate']),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory AdBanner.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AdBanner.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'bannerId': bannerId,
      'title': title.trim(),
      'titleHi': titleHi.trim(),
      'subtitle': subtitle.trim(),
      'subtitleHi': subtitleHi.trim(),
      'badgeText': badgeText.trim(),
      'imageUrl': imageUrl.trim(),
      'placement': placement.value,
      'targetType': targetType.value,
      'targetId': targetId.trim(),
      'targetLabel': targetLabel.trim(),
      if (areaId.trim().isNotEmpty) 'areaId': areaId.trim(),
      'sortOrder': sortOrder,
      'isActive': isActive,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateFirestoreMap() {
    return <String, dynamic>{
      'title': title.trim(),
      'titleHi': titleHi.trim(),
      'subtitle': subtitle.trim(),
      'subtitleHi': subtitleHi.trim(),
      'badgeText': badgeText.trim(),
      'imageUrl': imageUrl.trim(),
      'placement': placement.value,
      'targetType': targetType.value,
      'targetId': targetId.trim(),
      'targetLabel': targetLabel.trim(),
      if (areaId.trim().isNotEmpty) 'areaId': areaId.trim(),
      'sortOrder': sortOrder,
      'isActive': isActive,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  AdBanner copyWith({
    String? title,
    String? titleHi,
    String? subtitle,
    String? subtitleHi,
    String? badgeText,
    String? imageUrl,
    BannerPlacement? placement,
    BannerTargetType? targetType,
    String? targetId,
    String? targetLabel,
    String? areaId,
    int? sortOrder,
    bool? isActive,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
  }) {
    return AdBanner(
      bannerId: bannerId,
      title: title ?? this.title,
      titleHi: titleHi ?? this.titleHi,
      subtitle: subtitle ?? this.subtitle,
      subtitleHi: subtitleHi ?? this.subtitleHi,
      badgeText: badgeText ?? this.badgeText,
      imageUrl: imageUrl ?? this.imageUrl,
      placement: placement ?? this.placement,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      targetLabel: targetLabel ?? this.targetLabel,
      areaId: areaId ?? this.areaId,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
