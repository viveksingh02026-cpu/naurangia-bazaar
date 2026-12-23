import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

/// Saved item inside a signed-in shopper's Naurangia Bazaar basket checklist.
/// Stores lightweight display fallbacks and user annotations, while live price
/// and stock status are always resolved from active public products.
class BasketItem {
  const BasketItem({
    required this.productId,
    required this.shopId,
    this.quantityCount = 1,
    this.isChecked = false,
    this.note = '',
    this.productName = '',
    this.productNameHi = '',
    this.brand = '',
    this.shopName = '',
    this.shopNameHi = '',
    this.unitLabel = '',
    this.savedPrice = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String productId;
  final String shopId;
  final int quantityCount;
  final bool isChecked;
  final String note;
  final String productName;
  final String productNameHi;
  final String brand;
  final String shopName;
  final String shopNameHi;
  final String unitLabel;
  final double savedPrice;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String localizedProductName(String languageCode) {
    if (languageCode == 'hi' && productNameHi.trim().isNotEmpty) {
      return productNameHi.trim();
    }
    return productName.trim();
  }

  String localizedShopName(String languageCode) {
    if (languageCode == 'hi' && shopNameHi.trim().isNotEmpty) {
      return shopNameHi.trim();
    }
    return shopName.trim();
  }

  factory BasketItem.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final parsedQty = parseInt(map['quantityCount'], fallback: 1);
    return BasketItem(
      productId: (map['productId'] as String?)?.trim().isNotEmpty == true
          ? (map['productId'] as String).trim()
          : (documentId ?? ''),
      shopId: (map['shopId'] as String? ?? '').trim(),
      quantityCount: parsedQty.clamp(1, 999),
      isChecked: parseBool(map['isChecked'], fallback: false),
      note: (map['note'] as String? ?? '').trim(),
      productName: (map['productName'] as String? ?? '').trim(),
      productNameHi: (map['productNameHi'] as String? ?? '').trim(),
      brand: (map['brand'] as String? ?? '').trim(),
      shopName: (map['shopName'] as String? ?? '').trim(),
      shopNameHi: (map['shopNameHi'] as String? ?? '').trim(),
      unitLabel: (map['unitLabel'] as String? ?? '').trim(),
      savedPrice: parseDouble(map['savedPrice'], fallback: 0),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory BasketItem.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return BasketItem.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'productId': productId,
      'shopId': shopId,
      'quantityCount': quantityCount.clamp(1, 999),
      'isChecked': isChecked,
      'note': note.trim(),
      'productName': productName.trim(),
      'productNameHi': productNameHi.trim(),
      'brand': brand.trim(),
      'shopName': shopName.trim(),
      'shopNameHi': shopNameHi.trim(),
      'unitLabel': unitLabel.trim(),
      'savedPrice': savedPrice,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  BasketItem copyWith({
    int? quantityCount,
    bool? isChecked,
    String? note,
    String? productName,
    String? productNameHi,
    String? brand,
    String? shopName,
    String? shopNameHi,
    String? unitLabel,
    double? savedPrice,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BasketItem(
      productId: productId,
      shopId: shopId,
      quantityCount: quantityCount ?? this.quantityCount,
      isChecked: isChecked ?? this.isChecked,
      note: note ?? this.note,
      productName: productName ?? this.productName,
      productNameHi: productNameHi ?? this.productNameHi,
      brand: brand ?? this.brand,
      shopName: shopName ?? this.shopName,
      shopNameHi: shopNameHi ?? this.shopNameHi,
      unitLabel: unitLabel ?? this.unitLabel,
      savedPrice: savedPrice ?? this.savedPrice,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
