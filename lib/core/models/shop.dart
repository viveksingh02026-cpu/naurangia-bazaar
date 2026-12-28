import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/verification_status.dart';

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
    this.areaId = 'naurangia',
    this.areaName = 'Naurangia',
    this.categoryId = 'cat-grocery',
    this.categoryName = 'Grocery',
    this.verificationStatus,
    this.rejectionReason = '',
    this.verificationDocs = const <String>[],
    this.upiId = '',
    this.upiQrUrl = '',
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.storefrontPaused = false,
    this.disabledActions = const <String>[],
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
  final String areaId;
  final String areaName;
  final String categoryId;
  final String categoryName;
  final VerificationStatus? verificationStatus;
  final String rejectionReason;
  final List<String> verificationDocs;
  final String upiId;
  final String upiQrUrl;
  final double ratingAvg;
  final int ratingCount;
  final bool storefrontPaused;
  final List<String> disabledActions;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  VerificationStatus get effectiveVerificationStatus =>
      verificationStatus ??
      (isApproved ? VerificationStatus.approved : VerificationStatus.pending);

  bool get isPubliclyVisible =>
      isApproved &&
      isActive &&
      !storefrontPaused &&
      effectiveVerificationStatus == VerificationStatus.approved;

  String localizedName(String languageCode) {
    if (languageCode == 'hi' && nameHi.trim().isNotEmpty) {
      return nameHi.trim();
    }
    return name;
  }

  factory Shop.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final rawSellerUid = (map['sellerUid'] as String?)?.trim();
    final rawDocs = (map['verificationDocs'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final areaId = (map['areaId'] as String? ?? 'naurangia').trim();
    final areaName = (map['areaName'] as String? ?? 'Naurangia').trim();
    final categoryId = (map['categoryId'] as String? ?? 'cat-grocery').trim();
    final categoryName = (map['categoryName'] as String? ?? 'Grocery').trim();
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
      areaId: areaId.isEmpty ? 'naurangia' : areaId,
      areaName: areaName.isEmpty ? 'Naurangia' : areaName,
      categoryId: categoryId.isEmpty ? 'cat-grocery' : categoryId,
      categoryName: categoryName.isEmpty ? 'Grocery' : categoryName,
      verificationStatus:
          VerificationStatus.tryParse(map['verificationStatus']),
      rejectionReason: (map['rejectionReason'] as String? ?? '').trim(),
      verificationDocs: rawDocs,
      upiId: (map['upiId'] as String? ?? '').trim(),
      upiQrUrl: (map['upiQrUrl'] as String? ?? '').trim(),
      ratingAvg: parseDouble(map['ratingAvg'], fallback: 0),
      ratingCount: parseInt(map['ratingCount'], fallback: 0),
      storefrontPaused: parseBool(map['storefrontPaused'], fallback: false),
      disabledActions:
          (map['disabledActions'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList(),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory Shop.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Shop.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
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
      'areaId': areaId,
      'areaName': areaName,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'verificationStatus': effectiveVerificationStatus.value,
      'upiId': upiId,
      'upiQrUrl': upiQrUrl,
      'ratingAvg': ratingAvg,
      'ratingCount': ratingCount,
      if (storefrontPaused) 'storefrontPaused': storefrontPaused,
      if (disabledActions.isNotEmpty) 'disabledActions': disabledActions,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Used when a new Seller self-registers; strictly creates a Pending application.
  Map<String, dynamic> toSellerApplicationCreateMap() {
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
      'isOpen': true,
      'isApproved': false,
      'isActive': true,
      'sellerUid': sellerUid,
      'areaId': areaId,
      'areaName': areaName,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'verificationStatus': VerificationStatus.pending.value,
      'upiId': upiId,
      'upiQrUrl': upiQrUrl,
      'ratingAvg': 0,
      'ratingCount': 0,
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
      'areaId': areaId,
      'areaName': areaName,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'upiId': upiId,
      'upiQrUrl': upiQrUrl,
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
      'areaId': areaId,
      'areaName': areaName,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'verificationStatus': effectiveVerificationStatus.value,
      'rejectionReason': rejectionReason,
      'verificationDocs': verificationDocs,
      'upiId': upiId,
      'upiQrUrl': upiQrUrl,
      'ratingAvg': ratingAvg,
      'ratingCount': ratingCount,
      'storefrontPaused': storefrontPaused,
      'disabledActions': disabledActions,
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
    String? areaId,
    String? areaName,
    String? categoryId,
    String? categoryName,
    VerificationStatus? verificationStatus,
    String? rejectionReason,
    List<String>? verificationDocs,
    String? upiId,
    String? upiQrUrl,
    double? ratingAvg,
    int? ratingCount,
    bool? storefrontPaused,
    List<String>? disabledActions,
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
      areaId: areaId ?? this.areaId,
      areaName: areaName ?? this.areaName,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      verificationDocs: verificationDocs ?? this.verificationDocs,
      upiId: upiId ?? this.upiId,
      upiQrUrl: upiQrUrl ?? this.upiQrUrl,
      ratingAvg: ratingAvg ?? this.ratingAvg,
      ratingCount: ratingCount ?? this.ratingCount,
      storefrontPaused: storefrontPaused ?? this.storefrontPaused,
      disabledActions: disabledActions ?? this.disabledActions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Private KYC & verification review state stored under `shops/{shopId}/private/verification`.
class ShopVerificationInfo {
  const ShopVerificationInfo({
    required this.shopId,
    this.sellerUid,
    this.verificationDocs = const <String>[],
    this.rejectionReason = '',
    this.updatedAt,
  });

  final String shopId;
  final String? sellerUid;
  final List<String> verificationDocs;
  final String rejectionReason;
  final DateTime? updatedAt;

  factory ShopVerificationInfo.fromMap(
    Map<String, dynamic> map, {
    String? fallbackShopId,
  }) {
    final rawSellerUid = (map['sellerUid'] as String?)?.trim();
    final rawDocs =
        (map['verificationDocs'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
    return ShopVerificationInfo(
      shopId: (map['shopId'] as String?)?.trim().isNotEmpty == true
          ? (map['shopId'] as String).trim()
          : (fallbackShopId ?? ''),
      sellerUid:
          (rawSellerUid == null || rawSellerUid.isEmpty) ? null : rawSellerUid,
      verificationDocs: rawDocs,
      rejectionReason: (map['rejectionReason'] as String? ?? '').trim(),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory ShopVerificationInfo.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String? fallbackShopId,
  }) {
    return ShopVerificationInfo.fromMap(
      doc.data() ?? const <String, dynamic>{},
      fallbackShopId: fallbackShopId,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'shopId': shopId,
      'sellerUid': sellerUid,
      'verificationDocs': verificationDocs,
      'rejectionReason': rejectionReason,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
