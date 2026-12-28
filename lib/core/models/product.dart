import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/stock_status.dart';
import 'package:naurangia_bazaar/core/models/verification_status.dart';

class Product {
  const Product({
    required this.productId,
    required this.shopId,
    this.areaId = '',
    required this.name,
    this.nameHi = '',
    required this.brand,
    required this.categoryId,
    required this.price,
    required this.quantity,
    required this.unit,
    required this.stockStatus,
    required this.imageUrl,
    this.description = '',
    this.comparisonKey = '',
    required this.isActive,
    this.isModeratedBlocked = false,
    this.shopPublic = true,
    this.mrp,
    this.availableStockCount = 25,
    this.imageUrls = const <String>[],
    this.approvalStatus = ProductApprovalStatus.approved,
    this.approvalNote = '',
    this.isFeatured = false,
    this.orderCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String productId;
  final String shopId;
  final String areaId;
  final String name;
  final String nameHi;
  final String brand;
  final String categoryId;
  final double price;
  final double quantity;
  final String unit;
  final StockStatus stockStatus;
  final String imageUrl;
  final String description;
  final String comparisonKey;
  final bool isActive;
  final bool isModeratedBlocked;
  final bool shopPublic;
  final double? mrp;
  final int availableStockCount;
  final List<String> imageUrls;
  final ProductApprovalStatus approvalStatus;
  final String approvalNote;
  final bool isFeatured;
  final int orderCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  double get effectiveMrp => (mrp != null && mrp! > price) ? mrp! : price;
  bool get hasDiscount => effectiveMrp > price && price >= 0;
  int get discountPercent {
    if (!hasDiscount || effectiveMrp <= 0) return 0;
    return (((effectiveMrp - price) / effectiveMrp) * 100).round().clamp(1, 95);
  }

  bool get isPubliclyVisible =>
      isActive &&
      !isModeratedBlocked &&
      shopPublic &&
      approvalStatus == ProductApprovalStatus.approved;

  List<String> get allImageUrls {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in <String>[imageUrl, ...imageUrls]) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seen.add(clean)) {
        result.add(clean);
      }
    }
    return result;
  }

  String localizedName(String languageCode) {
    if (languageCode == 'hi' && nameHi.trim().isNotEmpty) {
      return nameHi.trim();
    }
    return name;
  }

  String get effectiveComparisonKey {
    if (comparisonKey.trim().isNotEmpty) return comparisonKey.trim();
    return buildComparisonKey(
      brand: brand,
      name: name,
      quantity: quantity,
      unit: unit,
    );
  }

  String get formattedPack {
    final qtyText = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toString();
    return '$qtyText $unit';
  }

  /// Normalizes brand, product name, quantity, and unit so identical products
  /// listed across multiple Naurangia shops group cleanly for price comparison.
  static String buildComparisonKey({
    required String brand,
    required String name,
    required double quantity,
    required String unit,
  }) {
    String clean(String input) => input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    String normalizeUnit(String rawUnit) {
      final u = rawUnit.trim().toLowerCase();
      switch (u) {
        case 'kilogram':
        case 'kilograms':
        case 'kgs':
          return 'kg';
        case 'gm':
        case 'gms':
        case 'gram':
        case 'grams':
          return 'g';
        case 'l':
        case 'ltr':
        case 'ltrs':
        case 'liter':
        case 'liters':
        case 'litres':
          return 'litre';
        case 'pc':
        case 'piece':
        case 'pieces':
          return 'pcs';
        case 'pkt':
        case 'packet':
        case 'packets':
          return 'pack';
        case 'dz':
        case 'doz':
          return 'dozen';
        default:
          return u;
      }
    }

    final qtyNormalized = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toString();
    return '${clean(brand)}::${clean(name)}::$qtyNormalized::${normalizeUnit(unit)}';
  }

  factory Product.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final name = (map['name'] as String? ?? '').trim();
    final brand = (map['brand'] as String? ?? '').trim();
    final quantity = parseDouble(map['quantity'], fallback: 1);
    final unit = (map['unit'] as String? ?? 'pcs').trim();
    final rawKey = (map['comparisonKey'] as String? ?? '').trim();
    final price = parseDouble(map['price']);
    final rawMrp = map['mrp'] != null ? parseDouble(map['mrp'], fallback: price) : null;
    final stockStatus = StockStatus.fromString(map['stockStatus']);
    final defaultStock = stockStatus == StockStatus.outOfStock
        ? 0
        : (stockStatus == StockStatus.lowStock ? 4 : 25);
    final parsedStock =
        parseInt(map['availableStockCount'], fallback: defaultStock);
    final extraImages = (map['imageUrls'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final approval = ProductApprovalStatus.tryParse(map['approvalStatus']) ??
        (parseBool(map['isModeratedBlocked'], fallback: false)
            ? ProductApprovalStatus.rejected
            : ProductApprovalStatus.pending);

    return Product(
      productId: (map['productId'] as String?)?.trim().isNotEmpty == true
          ? (map['productId'] as String).trim()
          : (documentId ?? ''),
      shopId: (map['shopId'] as String? ?? '').trim(),
      areaId: (map['areaId'] as String? ?? '').trim(),
      name: name,
      nameHi: (map['nameHi'] as String? ?? '').trim(),
      brand: brand,
      categoryId: (map['categoryId'] as String? ?? '').trim(),
      price: price,
      quantity: quantity <= 0 ? 1 : quantity,
      unit: unit.isEmpty ? 'pcs' : unit,
      stockStatus: stockStatus,
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      description: (map['description'] as String? ?? '').trim(),
      comparisonKey: rawKey.isNotEmpty
          ? rawKey
          : buildComparisonKey(
              brand: brand,
              name: name,
              quantity: quantity <= 0 ? 1 : quantity,
              unit: unit.isEmpty ? 'pcs' : unit,
            ),
      isActive: parseBool(map['isActive'], fallback: true),
      isModeratedBlocked: parseBool(map['isModeratedBlocked'], fallback: false),
      shopPublic: parseBool(map['shopPublic'], fallback: true),
      mrp: rawMrp != null && rawMrp > price ? rawMrp : null,
      availableStockCount: parsedStock < 0 ? 0 : parsedStock,
      imageUrls: extraImages,
      approvalStatus: approval,
      approvalNote: (map['approvalNote'] as String? ?? '').trim(),
      isFeatured: parseBool(map['isFeatured'], fallback: false),
      orderCount: parseInt(map['orderCount'], fallback: 0),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory Product.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Product.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'productId': productId,
      'shopId': shopId,
      if (areaId.trim().isNotEmpty) 'areaId': areaId.trim(),
      'name': name,
      'nameHi': nameHi,
      'brand': brand,
      'categoryId': categoryId,
      'price': price,
      'mrp': effectiveMrp,
      'discountPercent': discountPercent,
      'quantity': quantity,
      'unit': unit,
      'availableStockCount': availableStockCount,
      'stockStatus': stockStatus.value,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'description': description,
      'comparisonKey': effectiveComparisonKey,
      'isActive': isActive,
      'isModeratedBlocked': isModeratedBlocked,
      'shopPublic': shopPublic,
      'approvalStatus': approvalStatus.value,
      'approvalNote': approvalNote,
      'isFeatured': isFeatured,
      'orderCount': orderCount,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateFirestoreMap() {
    return <String, dynamic>{
      'name': name,
      if (areaId.trim().isNotEmpty) 'areaId': areaId.trim(),
      'nameHi': nameHi,
      'brand': brand,
      'categoryId': categoryId,
      'price': price,
      'mrp': effectiveMrp,
      'discountPercent': discountPercent,
      'quantity': quantity,
      'unit': unit,
      'availableStockCount': availableStockCount,
      'stockStatus': stockStatus.value,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'description': description,
      'comparisonKey': effectiveComparisonKey,
      'isActive': isActive,
      'shopPublic': shopPublic,
      'approvalStatus': approvalStatus.value,
      'approvalNote': approvalNote,
      'isFeatured': isFeatured,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'productId': productId,
      'shopId': shopId,
      'areaId': areaId,
      'name': name,
      'nameHi': nameHi,
      'brand': brand,
      'categoryId': categoryId,
      'price': price,
      'mrp': effectiveMrp,
      'discountPercent': discountPercent,
      'quantity': quantity,
      'unit': unit,
      'availableStockCount': availableStockCount,
      'stockStatus': stockStatus.value,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'description': description,
      'comparisonKey': effectiveComparisonKey,
      'isActive': isActive,
      'isModeratedBlocked': isModeratedBlocked,
      'shopPublic': shopPublic,
      'approvalStatus': approvalStatus.value,
      'approvalNote': approvalNote,
      'isFeatured': isFeatured,
      'orderCount': orderCount,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  Product copyWith({
    String? areaId,
    String? name,
    String? nameHi,
    String? brand,
    String? categoryId,
    double? price,
    double? mrp,
    bool clearMrp = false,
    double? quantity,
    String? unit,
    int? availableStockCount,
    StockStatus? stockStatus,
    String? imageUrl,
    List<String>? imageUrls,
    String? description,
    String? comparisonKey,
    bool? isActive,
    bool? isModeratedBlocked,
    bool? shopPublic,
    ProductApprovalStatus? approvalStatus,
    String? approvalNote,
    bool? isFeatured,
    int? orderCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final nextName = name ?? this.name;
    final nextBrand = brand ?? this.brand;
    final nextQuantity = quantity ?? this.quantity;
    final nextUnit = unit ?? this.unit;
    return Product(
      productId: productId,
      shopId: shopId,
      areaId: areaId ?? this.areaId,
      name: nextName,
      nameHi: nameHi ?? this.nameHi,
      brand: nextBrand,
      categoryId: categoryId ?? this.categoryId,
      price: price ?? this.price,
      mrp: clearMrp ? null : (mrp ?? this.mrp),
      quantity: nextQuantity,
      unit: nextUnit,
      availableStockCount: availableStockCount ?? this.availableStockCount,
      stockStatus: stockStatus ?? this.stockStatus,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      description: description ?? this.description,
      comparisonKey: comparisonKey ??
          buildComparisonKey(
            brand: nextBrand,
            name: nextName,
            quantity: nextQuantity,
            unit: nextUnit,
          ),
      isActive: isActive ?? this.isActive,
      isModeratedBlocked: isModeratedBlocked ?? this.isModeratedBlocked,
      shopPublic: shopPublic ?? this.shopPublic,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      approvalNote: approvalNote ?? this.approvalNote,
      isFeatured: isFeatured ?? this.isFeatured,
      orderCount: orderCount ?? this.orderCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
