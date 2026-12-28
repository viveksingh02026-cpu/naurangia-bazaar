import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';

class CustomerSearchScreen extends ConsumerStatefulWidget {
  const CustomerSearchScreen({
    super.key,
    this.initialQuery = '',
  });

  final String initialQuery;

  @override
  ConsumerState<CustomerSearchScreen> createState() =>
      _CustomerSearchScreenState();
}

class _CustomerSearchScreenState extends ConsumerState<CustomerSearchScreen> {
  late final TextEditingController _searchCtrl;
  String _selectedCategoryId = 'all';
  bool _inStockOnly = false;
  String _sortMode = 'recent';

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant CustomerSearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != _searchCtrl.text) {
      _searchCtrl.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final useCdn = ref.watch(useCdnCatalogProvider);
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final selectedArea =
        areas.where((a) => a.areaId == selectedAreaId).firstOrNull;
    final needsAreaSelection =
        useCdn && (selectedAreaId.isEmpty || selectedAreaId == 'all');
    final shopsAsync = ref.watch(publicShopsProvider);
    final productsAsync = ref.watch(publicProductsProvider);
    final categories =
        ref.watch(activeCategoriesProvider).value ?? const <MarketCategory>[];

    if (!needsAreaSelection && productsAsync.isLoading && shopsAsync.isLoading) {
      return AppLoadingState(message: strings.loading);
    }

    final shops = shopsAsync.value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};
    final categoriesById = {for (final c in categories) c.categoryId: c};
    final allProducts = productsAsync.value ?? const <Product>[];

    final q = _searchCtrl.text.trim().toLowerCase();

    final matchingShops = q.isEmpty
        ? const <Shop>[]
        : shops.where((s) {
            return '${s.name} ${s.nameHi} ${s.ownerName} ${s.address} ${s.landmark}'
                .toLowerCase()
                .contains(q);
          }).toList();

    final filteredProducts = allProducts.where((p) {
      if (!p.isPubliclyVisible) return false;
      final shop = shopsById[p.shopId];
      if (shop == null) return false;

      if (_selectedCategoryId != 'all' && p.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_inStockOnly && p.stockStatus == StockStatus.outOfStock) {
        return false;
      }
      if (q.isEmpty) return true;
      final cat = categoriesById[p.categoryId];
      final haystack =
          '${p.name} ${p.nameHi} ${p.brand} ${shop.name} ${shop.nameHi} ${cat?.nameEn ?? ''} ${cat?.nameHi ?? ''}'
              .toLowerCase();
      return haystack.contains(q);
    }).toList();

    if (_sortMode == 'price_asc') {
      filteredProducts.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sortMode == 'price_desc') {
      filteredProducts.sort((a, b) => b.price.compareTo(a.price));
    } else {
      filteredProducts.sort((a, b) {
        final ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
    }

    final groups = PriceComparisonEngine.buildGroups(
      products: allProducts.where((p) => shopsById.containsKey(p.shopId)).toList(),
      shopsById: shopsById,
    );
    final offerCounts = {for (final g in groups) g.comparisonKey: g.shopCount};
    final bestPrices = {for (final g in groups) g.comparisonKey: g.minPrice};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: strings.searchHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
        if (useCdn && areas.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (selectedArea != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      '${strings.selectArea}:',
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                for (final a in areas)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(a.localizedName(strings.languageCode)),
                      selected: selectedAreaId == a.areaId,
                      onSelected: (_) => ref
                          .read(selectedAreaIdProvider.notifier)
                          .select(a.areaId),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (needsAreaSelection)
          AppEmptyState(
            icon: Icons.location_on_outlined,
            title: strings.selectArea,
            subtitle: strings.isHindi
                ? 'खोज करने के लिए पहले अपना क्षेत्र चुनें।'
                : 'Select your area above to search local shops and products.',
          )
        else ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              label: Text(strings.inStockOnly),
              selected: _inStockOnly,
              onSelected: (v) => setState(() => _inStockOnly = v),
            ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<String>(
                initialValue: _sortMode,
                isExpanded: true,
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'recent',
                    child: Text(strings.sortRecent),
                  ),
                  DropdownMenuItem(
                    value: 'price_asc',
                    child: Text(strings.sortPriceLow),
                  ),
                  DropdownMenuItem(
                    value: 'price_desc',
                    child: Text(strings.sortPriceHigh),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _sortMode = v);
                },
              ),
            ),
          ],
        ),
        if (categories.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(strings.filterAll),
                    selected: _selectedCategoryId == 'all',
                    onSelected: (_) =>
                        setState(() => _selectedCategoryId = 'all'),
                  ),
                ),
                ...categories.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c.localizedName(strings.languageCode)),
                      selected: _selectedCategoryId == c.categoryId,
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = c.categoryId),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (matchingShops.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            strings.shops,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...matchingShops.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CustomerShopCard(
                shop: s,
                productCount: allProducts
                    .where((p) => p.shopId == s.shopId && p.isActive)
                    .length,
                strings: strings,
                onTap: () => context.go('/shops/${s.shopId}'),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          '${strings.featuredProducts} (${filteredProducts.length})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (filteredProducts.isEmpty)
          AppEmptyState(
            icon: Icons.search_off_rounded,
            title: strings.noProductsFound,
            subtitle: strings.priceNote,
          )
        else
          ...filteredProducts.map((p) {
            final count = offerCounts[p.effectiveComparisonKey] ?? 1;
            final isBest = count > 1 &&
                p.price == bestPrices[p.effectiveComparisonKey] &&
                p.stockStatus != StockStatus.outOfStock;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CustomerProductCard(
                product: p,
                shop: shopsById[p.shopId],
                strings: strings,
                offerCount: count,
                isBestPrice: isBest,
                onTap: () => context.go('/products/${p.productId}'),
              ),
            );
          }),
        ],
      ],
    );
  }
}
