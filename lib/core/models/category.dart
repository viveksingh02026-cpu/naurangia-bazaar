import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class MarketCategory {
  const MarketCategory({
    required this.categoryId,
    required this.nameEn,
    required this.nameHi,
    required this.iconKey,
    required this.sortOrder,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  final String categoryId;
  final String nameEn;
  final String nameHi;
  final String iconKey;
  final int sortOrder;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String localizedName(String languageCode) {
    if (languageCode == 'hi' && nameHi.trim().isNotEmpty) {
      return nameHi.trim();
    }
    return nameEn;
  }

  factory MarketCategory.fromMap(Map<String, dynamic> map, {String? documentId}) {
    return MarketCategory(
      categoryId: (map['categoryId'] as String?)?.trim().isNotEmpty == true
          ? (map['categoryId'] as String).trim()
          : (documentId ?? ''),
      nameEn: (map['nameEn'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      iconKey: (map['iconKey'] as String? ?? 'category').trim(),
      sortOrder: parseInt(map['sortOrder']),
      isActive: parseBool(map['isActive'], fallback: true),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory MarketCategory.fromDocument(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    return MarketCategory.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'categoryId': categoryId,
      'nameEn': nameEn,
      'nameHi': nameHi,
      'iconKey': iconKey,
      'sortOrder': sortOrder,
      'isActive': isActive,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateFirestoreMap() {
    return <String, dynamic>{
      'nameEn': nameEn,
      'nameHi': nameHi,
      'iconKey': iconKey,
      'sortOrder': sortOrder,
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  MarketCategory copyWith({
    String? nameEn,
    String? nameHi,
    String? iconKey,
    int? sortOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MarketCategory(
      categoryId: categoryId,
      nameEn: nameEn ?? this.nameEn,
      nameHi: nameHi ?? this.nameHi,
      iconKey: iconKey ?? this.iconKey,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
