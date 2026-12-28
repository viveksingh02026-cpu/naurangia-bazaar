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

        final selectedId = _selectedCategoryId;
        final filtered = selectedId == null || selectedId.isEmpty
            ? visibleProducts
            : visibleProducts
                .where((p) => p.categoryId == selectedId)
                .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
          children: [
            Text(
              strings.categories,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ChoiceChip(
                  label: Text('${strings.filterAll} (${visibleProducts.length})'),
                  selected: selectedId == null || selectedId.isEmpty,
                  onSelected: (_) =>
                      setState(() => _selectedCategoryId = null),
                ),
                ...categories.map((cat) {
                  final count = visibleProducts
                      .where((p) => p.categoryId == cat.categoryId)
                      .length;
                  return ChoiceChip(
                    avatar: cat.imageUrl.trim().isNotEmpty
                        ? BazaarImage(
                            imageUrl: cat.imageUrl,
                            width: 20,
                            height: 20,
                            borderRadius: 999,
                            fit: BoxFit.cover,
                            fallbackIcon: categoryIconForKey(cat.iconKey),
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
                    onSelected: (_) =>
                        setState(() => _selectedCategoryId = cat.categoryId),
                  );
                }),
              ],
            ),
            const SizedBox(height: 18),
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
        );
      },
    );
  }
}
