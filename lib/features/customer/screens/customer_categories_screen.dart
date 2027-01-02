import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';

class CustomerCategoriesScreen extends ConsumerStatefulWidget {
  const CustomerCategoriesScreen({
    super.key,
    this.initialCategoryId,
  });

  final String? initialCategoryId;

  @override
  ConsumerState<CustomerCategoriesScreen> createState() =>
      _CustomerCategoriesScreenState();
}

class _CustomerCategoriesScreenState
    extends ConsumerState<CustomerCategoriesScreen> {
  String? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
  }

  @override
  void didUpdateWidget(covariant CustomerCategoriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategoryId != oldWidget.initialCategoryId) {
      _selectedCategoryId = widget.initialCategoryId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final products =
        ref.watch(publicProductsProvider).value ?? const <Product>[];
    final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};

    return categoriesAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: strings.errorGeneric,
        retryLabel: strings.retry,
        onRetry: () => ref.invalidate(activeCategoriesProvider),
      ),
      data: (categories) {
        if (categories.isEmpty) {
          return AppEmptyState(
            icon: Icons.category_outlined,
            title: strings.noDataYet,
          );
        }

        final visibleProducts = products
            .where((p) => p.isPubliclyVisible && shopsById.containsKey(p.shopId))
            .toList();

        // Hide categories that have 0 visible products on the customer side.
        final countsByCategory = <String, int>{};
        for (final p in visibleProducts) {
          countsByCategory.update(p.categoryId, (c) => c + 1, ifAbsent: () => 1);
        }
        final nonEmptyCategories = categories
            .where((cat) => (countsByCategory[cat.categoryId] ?? 0) > 0)
            .toList(growable: false);

        final rawSelectedId = _selectedCategoryId;
        final selectedId = (rawSelectedId != null &&
                rawSelectedId.isNotEmpty &&
                nonEmptyCategories.any((c) => c.categoryId == rawSelectedId))
            ? rawSelectedId
            : null;
        final filtered = selectedId == null
            ? visibleProducts
            : visibleProducts
                .where((p) => p.categoryId == selectedId)
                .toList();

        return RefreshIndicator(
          onRefresh: () => refreshCustomerCatalog(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Text(
                strings.categories,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          '${strings.filterAll} (${visibleProducts.length})',
                        ),
                        selected: selectedId == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategoryId = null),
                      ),
                    ),
                    ...nonEmptyCategories.map((cat) {
                      final count = countsByCategory[cat.categoryId] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: cat.imageUrl.trim().isNotEmpty
                              ? BazaarImage(
                                  imageUrl: cat.imageUrl,
                                  width: 20,
                                  height: 20,
                                  borderRadius: 999,
                                  fit: BoxFit.cover,
                                  fallbackIcon:
                                      categoryIconForKey(cat.iconKey),
                                )
                              : Icon(
                                  categoryIconForKey(cat.iconKey),
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                          label: Text(
                            '${cat.localizedName(strings.languageCode)} ($count)',
                          ),
                          selected: selectedId == cat.categoryId,
                          onSelected: (_) => setState(
                            () => _selectedCategoryId = cat.categoryId,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (filtered.isEmpty)
                AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: strings.noProductsFound,
                )
              else
                ...filtered.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CustomerProductCard(
                      product: p,
                      shop: shopsById[p.shopId],
                      strings: strings,
                      onTap: () => context.push('/products/${p.productId}'),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
