import 'package:naurangia_bazaar/core/models/product.dart';
import 'package:naurangia_bazaar/core/models/shop.dart';
import 'package:naurangia_bazaar/core/models/stock_status.dart';

class PriceComparisonEntry {
  const PriceComparisonEntry({
    required this.product,
    required this.shop,
    required this.isLowestPrice,
  });

  final Product product;
  final Shop shop;
  final bool isLowestPrice;
}

class PriceComparisonGroup {
  const PriceComparisonGroup({
    required this.comparisonKey,
    required this.displayName,
    required this.brand,
    required this.packLabel,
    required this.minPrice,
    required this.maxPrice,
    required this.entries,
  });

  final String comparisonKey;
  final String displayName;
  final String brand;
  final String packLabel;
  final double minPrice;
  final double maxPrice;
  final List<PriceComparisonEntry> entries;

  double get savings => maxPrice - minPrice;
  int get shopCount => entries.map((e) => e.shop.shopId).toSet().length;
}

class PriceComparisonEngine {
  const PriceComparisonEngine._();

  /// Groups active products from approved/active shops by normalized comparisonKey
  /// and sorts offers by price ascending (in-stock items prioritized on ties).
  static List<PriceComparisonGroup> buildGroups({
    required List<Product> products,
    required Map<String, Shop> shopsById,
    String query = '',
    bool onlyMultiShop = false,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final grouped = <String, List<Product>>{};

    for (final product in products) {
      if (!product.isPubliclyVisible) continue;
      final shop = shopsById[product.shopId];
      if (shop == null || !shop.isPubliclyVisible) continue;

      if (normalizedQuery.isNotEmpty) {
        final haystack =
            '${product.name} ${product.nameHi} ${product.brand} ${shop.name}'
                .toLowerCase();
        if (!haystack.contains(normalizedQuery)) continue;
      }

      grouped
          .putIfAbsent(product.effectiveComparisonKey, () => <Product>[])
          .add(product);
    }

    final groups = <PriceComparisonGroup>[];
    for (final entry in grouped.entries) {
      final items = entry.value;
      final distinctShops = items.map((p) => p.shopId).toSet().length;
      if (onlyMultiShop && distinctShops < 2) continue;

      items.sort((a, b) {
        final priceCmp = a.price.compareTo(b.price);
        if (priceCmp != 0) return priceCmp;
        // Prefer in-stock before low-stock before out-of-stock when prices tie.
        return a.stockStatus.index.compareTo(b.stockStatus.index);
      });

      final minPrice = items.first.price;
      final maxPrice = items.last.price;

      final comparisonEntries = items.map((p) {
        final shop = shopsById[p.shopId]!;
        final isLowest =
            p.price == minPrice && p.stockStatus != StockStatus.outOfStock;
        return PriceComparisonEntry(
          product: p,
          shop: shop,
          isLowestPrice: isLowest,
        );
      }).toList();

      final lead = items.first;
      groups.add(
        PriceComparisonGroup(
          comparisonKey: entry.key,
          displayName: lead.name,
          brand: lead.brand,
          packLabel: lead.formattedPack,
          minPrice: minPrice,
          maxPrice: maxPrice,
          entries: comparisonEntries,
        ),
      );
    }

    groups.sort((a, b) {
      final multiCmp = b.shopCount.compareTo(a.shopCount);
      if (multiCmp != 0) return multiCmp;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return groups;
  }

  /// Finds all sibling offers for a specific product across approved shops.
  static PriceComparisonGroup? groupForProduct({
    required Product target,
    required List<Product> allProducts,
    required Map<String, Shop> shopsById,
  }) {
    final groups = buildGroups(
      products: allProducts,
      shopsById: shopsById,
    );
    for (final g in groups) {
      if (g.comparisonKey == target.effectiveComparisonKey) {
        return g;
      }
    }
    return null;
  }
}
