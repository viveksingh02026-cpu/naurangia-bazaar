import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class MarketArea {
  const MarketArea({
    required this.areaId,
    required this.nameEn,
    this.nameHi = '',
    this.pinCode = '',
    this.deliveryMinutes = 45,
    this.sortOrder = 0,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  final String areaId;
  final String nameEn;
  final String nameHi;
  final String pinCode;
  final int deliveryMinutes;
  final int sortOrder;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String localizedName(String languageCode) {
    if (languageCode == 'hi' && nameHi.trim().isNotEmpty) {
      return nameHi.trim();
    }
    return nameEn.trim();
  }

  factory MarketArea.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final eta = parseInt(map['deliveryMinutes'], fallback: 45);
    return MarketArea(
      areaId: (map['areaId'] as String?)?.trim().isNotEmpty == true
          ? (map['areaId'] as String).trim()
          : (documentId ?? ''),
      nameEn: (map['nameEn'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      pinCode: (map['pinCode'] as String? ?? '').trim(),
      deliveryMinutes: eta.clamp(10, 240),
      sortOrder: parseInt(map['sortOrder'], fallback: 0),
      isActive: parseBool(map['isActive'], fallback: true),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory MarketArea.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return MarketArea.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'areaId': areaId,
      'nameEn': nameEn.trim(),
      'nameHi': nameHi.trim(),
      'pinCode': pinCode.trim(),
      'deliveryMinutes': deliveryMinutes.clamp(10, 240),
      'sortOrder': sortOrder,
      'isActive': isActive,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateFirestoreMap() {
    return <String, dynamic>{
      'nameEn': nameEn.trim(),
      'nameHi': nameHi.trim(),
      'pinCode': pinCode.trim(),
      'deliveryMinutes': deliveryMinutes.clamp(10, 240),
      'sortOrder': sortOrder,
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  MarketArea copyWith({
    String? nameEn,
    String? nameHi,
    String? pinCode,
    int? deliveryMinutes,
    int? sortOrder,
    bool? isActive,
  }) {
    return MarketArea(
      areaId: areaId,
      nameEn: nameEn ?? this.nameEn,
      nameHi: nameHi ?? this.nameHi,
      pinCode: pinCode ?? this.pinCode,
      deliveryMinutes: deliveryMinutes ?? this.deliveryMinutes,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
