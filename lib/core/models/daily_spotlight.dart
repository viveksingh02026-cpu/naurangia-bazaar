import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class SpotlightShop {
  const SpotlightShop({
    this.shopId = '',
    this.shopName = '',
    this.area = '',
    this.tagline = '',
    this.taglineHi = '',
    this.imageUrl = '',
    this.isActive = false,
    this.updatedAt,
  });

  final String shopId;
  final String shopName;
  final String area;
  final String tagline;
  final String taglineHi;
  final String imageUrl;
  final bool isActive;
  final DateTime? updatedAt;

  bool get isDisplayable =>
      isActive && shopId.trim().isNotEmpty && shopName.trim().isNotEmpty;

  String localizedTagline(String languageCode) {
    if (languageCode == 'hi' && taglineHi.trim().isNotEmpty) {
      return taglineHi.trim();
    }
    if (tagline.trim().isNotEmpty) return tagline.trim();
    return taglineHi.trim();
  }

  factory SpotlightShop.fromMap(Map<String, dynamic>? map) {
    if (map == null || map.isEmpty) return const SpotlightShop();
    return SpotlightShop(
      shopId: (map['shopId'] as String? ?? '').trim(),
      shopName: (map['shopName'] as String? ?? '').trim(),
      area: (map['area'] as String? ?? '').trim(),
      tagline: (map['tagline'] as String? ?? '').trim(),
      taglineHi: (map['taglineHi'] as String? ?? '').trim(),
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      isActive: parseBool(map['isActive'], fallback: false),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'shopId': shopId.trim(),
      'shopName': shopName.trim(),
      'area': area.trim(),
      'tagline': tagline.trim(),
      'taglineHi': taglineHi.trim(),
      'imageUrl': imageUrl.trim(),
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  SpotlightShop copyWith({
    String? shopId,
    String? shopName,
    String? area,
    String? tagline,
    String? taglineHi,
    String? imageUrl,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return SpotlightShop(
      shopId: shopId ?? this.shopId,
      shopName: shopName ?? this.shopName,
      area: area ?? this.area,
      tagline: tagline ?? this.tagline,
      taglineHi: taglineHi ?? this.taglineHi,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SpotlightProduct {
  const SpotlightProduct({
    this.productId = '',
    this.shopId = '',
    this.shopName = '',
    this.productName = '',
    this.price = 0,
    this.mrp = 0,
    this.imageUrl = '',
    this.area = '',
    this.isActive = false,
    this.updatedAt,
  });

  final String productId;
  final String shopId;
  final String shopName;
  final String productName;
  final double price;
  final double mrp;
  final String imageUrl;
  final String area;
  final bool isActive;
  final DateTime? updatedAt;

  bool get isDisplayable =>
      isActive &&
      productId.trim().isNotEmpty &&
      productName.trim().isNotEmpty &&
      price >= 0;

  double get effectiveMrp => mrp > price ? mrp : price;
  bool get hasDiscount => effectiveMrp > price && effectiveMrp > 0;
  int get discountPercent {
    if (!hasDiscount) return 0;
    return (((effectiveMrp - price) / effectiveMrp) * 100).round().clamp(1, 95);
  }

  factory SpotlightProduct.fromMap(Map<String, dynamic>? map) {
    if (map == null || map.isEmpty) return const SpotlightProduct();
    final price = parseDouble(map['price']);
    final mrp = parseDouble(map['mrp'], fallback: price);
    return SpotlightProduct(
      productId: (map['productId'] as String? ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      shopName: (map['shopName'] as String? ?? '').trim(),
      productName: (map['productName'] as String? ?? '').trim(),
      price: price < 0 ? 0 : price,
      mrp: mrp < price ? price : mrp,
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      area: (map['area'] as String? ?? '').trim(),
      isActive: parseBool(map['isActive'], fallback: false),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'productId': productId.trim(),
      'shopId': shopId.trim(),
      'shopName': shopName.trim(),
      'productName': productName.trim(),
      'price': price < 0 ? 0 : price,
      'mrp': effectiveMrp,
      'imageUrl': imageUrl.trim(),
      'area': area.trim(),
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  SpotlightProduct copyWith({
    String? productId,
    String? shopId,
    String? shopName,
    String? productName,
    double? price,
    double? mrp,
    String? imageUrl,
    String? area,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return SpotlightProduct(
      productId: productId ?? this.productId,
      shopId: shopId ?? this.shopId,
      shopName: shopName ?? this.shopName,
      productName: productName ?? this.productName,
      price: price ?? this.price,
      mrp: mrp ?? this.mrp,
      imageUrl: imageUrl ?? this.imageUrl,
      area: area ?? this.area,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class DailySpotlight {
  const DailySpotlight({
    this.shopOfTheDay = const SpotlightShop(),
    this.productOfTheDay = const SpotlightProduct(),
    this.updatedAt,
  });

  final SpotlightShop shopOfTheDay;
  final SpotlightProduct productOfTheDay;
  final DateTime? updatedAt;

  bool get hasAnyActive =>
      shopOfTheDay.isDisplayable || productOfTheDay.isDisplayable;

  factory DailySpotlight.fromMap(Map<String, dynamic>? map) {
    if (map == null || map.isEmpty) return const DailySpotlight();
    final rawShop = map['shopOfTheDay'];
    final rawProduct = map['productOfTheDay'];
    return DailySpotlight(
      shopOfTheDay: SpotlightShop.fromMap(
        rawShop is Map ? Map<String, dynamic>.from(rawShop) : null,
      ),
      productOfTheDay: SpotlightProduct.fromMap(
        rawProduct is Map ? Map<String, dynamic>.from(rawProduct) : null,
      ),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory DailySpotlight.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return DailySpotlight.fromMap(doc.data());
  }

  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'shopOfTheDay': shopOfTheDay.toFirestoreMap(),
      'productOfTheDay': productOfTheDay.toFirestoreMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  DailySpotlight copyWith({
    SpotlightShop? shopOfTheDay,
    SpotlightProduct? productOfTheDay,
    DateTime? updatedAt,
  }) {
    return DailySpotlight(
      shopOfTheDay: shopOfTheDay ?? this.shopOfTheDay,
      productOfTheDay: productOfTheDay ?? this.productOfTheDay,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
