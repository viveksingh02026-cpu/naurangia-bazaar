import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class Shop {
  const Shop({
    required this.shopId,
    required this.name,
    this.nameHi = '',
    required this.ownerName,
    required this.phone,
    required this.whatsapp,
    required this.address,
    this.landmark = '',
    this.description = '',
    this.openingHours = '08:00 AM - 09:00 PM',
    this.imageUrl = '',
    this.posterUrl = '',
    required this.isOpen,
    required this.isApproved,
    required this.isActive,
    this.sellerUid,
    this.createdAt,
    this.updatedAt,
  });

  final String shopId;
  final String name;
  final String nameHi;
  final String ownerName;
  final String phone;
  final String whatsapp;
  final String address;
  final String landmark;
  final String description;
  final String openingHours;
  final String imageUrl;
  final String posterUrl;
  final bool isOpen;
  final bool isApproved;
  final bool isActive;
  final String? sellerUid;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPubliclyVisible => isApproved && isActive;

  String localizedName(String languageCode) {
    if (languageCode == 'hi' && nameHi.trim().isNotEmpty) {
      return nameHi.trim();
    }
    return name;
  }

  factory Shop.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final rawSellerUid = (map['sellerUid'] as String?)?.trim();
    return Shop(
      shopId: (map['shopId'] as String?)?.trim().isNotEmpty == true
          ? (map['shopId'] as String).trim()
          : (documentId ?? ''),
      name: (map['name'] as String? ?? '').trim(),
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      ownerName: (map['ownerName'] as String? ?? '').trim(),
      phone: (map['phone'] as String? ?? '').trim(),
      whatsapp: (map['whatsapp'] as String? ?? '').trim(),
      address: (map['address'] as String? ?? '').trim(),
      landmark: (map['landmark'] as String? ?? '').trim(),
      description: (map['description'] as String? ?? '').trim(),
      openingHours:
          (map['openingHours'] as String? ?? '08:00 AM - 09:00 PM').trim(),
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      posterUrl: (map['posterUrl'] as String? ?? '').trim(),
      isOpen: parseBool(map['isOpen'], fallback: true),
      isApproved: parseBool(map['isApproved'], fallback: false),
      isActive: parseBool(map['isActive'], fallback: true),
      sellerUid:
          (rawSellerUid == null || rawSellerUid.isEmpty) ? null : rawSellerUid,
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory Shop.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Shop.fromMap(doc.data() ?? const <String, dynamic>{}, documentId: doc.id);
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'shopId': shopId,
      'name': name,
      'nameHi': nameHi,
      'ownerName': ownerName,
      'phone': phone,
      'whatsapp': whatsapp,
      'address': address,
      'landmark': landmark,
      'description': description,
      'openingHours': openingHours,
      'imageUrl': imageUrl,
      'posterUrl': posterUrl,
      'isOpen': isOpen,
      'isApproved': isApproved,
      'isActive': isActive,
      'sellerUid': sellerUid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Permitted fields that a Seller can update on their own verified shop.
  Map<String, dynamic> toSellerPermittedUpdateMap() {
    return <String, dynamic>{
      'phone': phone,
      'whatsapp': whatsapp,
      'address': address,
      'landmark': landmark,
      'description': description,
      'openingHours': openingHours,
      'imageUrl': imageUrl,
      'posterUrl': posterUrl,
      'isOpen': isOpen,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'shopId': shopId,
      'name': name,
      'nameHi': nameHi,
      'ownerName': ownerName,
      'phone': phone,
      'whatsapp': whatsapp,
      'address': address,
      'landmark': landmark,
      'description': description,
      'openingHours': openingHours,
      'imageUrl': imageUrl,
      'posterUrl': posterUrl,
      'isOpen': isOpen,
      'isApproved': isApproved,
      'isActive': isActive,
      'sellerUid': sellerUid,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  Shop copyWith({
    String? name,
    String? nameHi,
    String? ownerName,
    String? phone,
    String? whatsapp,
    String? address,
    String? landmark,
    String? description,
    String? openingHours,
    String? imageUrl,
    String? posterUrl,
    bool? isOpen,
    bool? isApproved,
    bool? isActive,
    String? sellerUid,
    bool clearSellerUid = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Shop(
      shopId: shopId,
      name: name ?? this.name,
      nameHi: nameHi ?? this.nameHi,
      ownerName: ownerName ?? this.ownerName,
      phone: phone ?? this.phone,
      whatsapp: whatsapp ?? this.whatsapp,
      address: address ?? this.address,
      landmark: landmark ?? this.landmark,
      description: description ?? this.description,
      openingHours: openingHours ?? this.openingHours,
      imageUrl: imageUrl ?? this.imageUrl,
      posterUrl: posterUrl ?? this.posterUrl,
      isOpen: isOpen ?? this.isOpen,
      isApproved: isApproved ?? this.isApproved,
      isActive: isActive ?? this.isActive,
      sellerUid: clearSellerUid ? null : (sellerUid ?? this.sellerUid),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
