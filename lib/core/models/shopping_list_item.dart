import 'package:naurangia_bazaar/core/models/product.dart';
import 'package:naurangia_bazaar/core/models/shop.dart';

/// Immutable item stored locally inside the customer's Shopping List
/// (`SharedPreferences`), independent of Firestore or login state.
class ShoppingListItem {
  const ShoppingListItem({
    required this.productId,
    required this.shopId,
    required this.productName,
    this.productNameHi = '',
    this.brand = '',
    this.shopName = '',
    this.unitLabel = '',
    required this.unitPrice,
    required this.mrp,
    this.imageUrl = '',
    required this.quantity,
  });

  final String productId;
  final String shopId;
  final String productName;
  final String productNameHi;
  final String brand;
  final String shopName;
  final String unitLabel;
  final double unitPrice;
  final double mrp;
  final String imageUrl;
  final int quantity;

  double get effectiveMrp => mrp > unitPrice ? mrp : unitPrice;
  double get lineTotal => unitPrice * quantity;
  double get lineSavings =>
      (effectiveMrp > unitPrice ? (effectiveMrp - unitPrice) : 0.0) * quantity;

  String localizedName(String languageCode) {
    if (languageCode == 'hi' && productNameHi.trim().isNotEmpty) {
      return productNameHi.trim();
    }
    return productName.trim();
  }

  String get displayTitle {
    final b = brand.trim();
    final n = productName.trim();
    if (b.isNotEmpty &&
        !n.toLowerCase().startsWith(b.toLowerCase()) &&
        b.toLowerCase() != 'local') {
      return '$b $n';
    }
    return n;
  }

  String localizedDisplayTitle(String languageCode) {
    final n = localizedName(languageCode);
    final b = brand.trim();
    if (b.isNotEmpty &&
        !n.toLowerCase().startsWith(b.toLowerCase()) &&
        b.toLowerCase() != 'local') {
      return '$b $n';
    }
    return n;
  }

  factory ShoppingListItem.fromProduct(
    Product product,
    Shop? shop, {
    int quantity = 1,
  }) {
    return ShoppingListItem(
      productId: product.productId,
      shopId: product.shopId,
      productName: product.name,
      productNameHi: product.nameHi,
      brand: product.brand,
      shopName: shop?.name ?? '',
      unitLabel: product.formattedPack,
      unitPrice: product.price,
      mrp: product.effectiveMrp,
      imageUrl: product.imageUrl,
      quantity: quantity.clamp(1, 999),
    );
  }

  factory ShoppingListItem.fromJson(Map<String, dynamic> json) {
    final qty = (json['quantity'] as num?)?.toInt() ?? 1;
    final price = (json['unitPrice'] as num?)?.toDouble() ?? 0.0;
    final mrp = (json['mrp'] as num?)?.toDouble() ?? price;
    return ShoppingListItem(
      productId: (json['productId'] as String? ?? '').trim(),
      shopId: (json['shopId'] as String? ?? '').trim(),
      productName: (json['productName'] as String? ?? '').trim(),
      productNameHi: (json['productNameHi'] as String? ?? '').trim(),
      brand: (json['brand'] as String? ?? '').trim(),
      shopName: (json['shopName'] as String? ?? '').trim(),
      unitLabel: (json['unitLabel'] as String? ?? '').trim(),
      unitPrice: price < 0 ? 0.0 : price,
      mrp: mrp < price ? price : mrp,
      imageUrl: (json['imageUrl'] as String? ?? '').trim(),
      quantity: qty.clamp(1, 999),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'productId': productId,
        'shopId': shopId,
        'productName': productName,
        'productNameHi': productNameHi,
        'brand': brand,
        'shopName': shopName,
        'unitLabel': unitLabel,
        'unitPrice': unitPrice,
        'mrp': effectiveMrp,
        'imageUrl': imageUrl,
        'quantity': quantity.clamp(1, 999),
      };

  ShoppingListItem copyWith({
    int? quantity,
    double? unitPrice,
    double? mrp,
    String? imageUrl,
    String? shopName,
  }) {
    return ShoppingListItem(
      productId: productId,
      shopId: shopId,
      productName: productName,
      productNameHi: productNameHi,
      brand: brand,
      shopName: shopName ?? this.shopName,
      unitLabel: unitLabel,
      unitPrice: unitPrice ?? this.unitPrice,
      mrp: mrp ?? this.mrp,
      imageUrl: imageUrl ?? this.imageUrl,
      quantity: (quantity ?? this.quantity).clamp(1, 999),
    );
  }
}

/// Remote-configurable Home Delivery thresholds & announcement fallback.
class AppDeliveryConfig {
  const AppDeliveryConfig({
    this.minOrderAmount = defaultMinOrderAmount,
    this.deliveryFee = defaultDeliveryFee,
    this.announcementText = '',
    this.deliverySlots = defaultDeliverySlots,
  });

  static const double defaultMinOrderAmount = 250.0;
  static const double defaultDeliveryFee = 15.0;
  static const List<String> defaultDeliverySlots = <String>[
    'Morning 11 AM–1 PM',
    'Evening 4 PM–6 PM',
  ];

  static const String homeDeliveryShopId = 'WK8PvZlS18LLiIRAGVgE';

  final double minOrderAmount;
  final double deliveryFee;
  final String announcementText;
  final List<String> deliverySlots;

  /// Resolves the top announcement text, replacing empty or stale "Coming Soon"
  /// placeholder text with a dynamic Home Delivery message.
  String get effectiveAnnouncementText {
    final trimmed = announcementText.trim();
    final lower = trimmed.toLowerCase();
    if (trimmed.isEmpty ||
        lower == 'coming soon' ||
        lower.startsWith('coming soon')) {
      final minLabel = minOrderAmount % 1 == 0
          ? minOrderAmount.toInt().toString()
          : minOrderAmount.toStringAsFixed(0);
      return '₹$minLabel+ ke order par Naurangia mein Home Delivery!';
    }
    return trimmed;
  }

  List<String> get effectiveDeliverySlots =>
      deliverySlots.isNotEmpty ? deliverySlots : defaultDeliverySlots;
}
