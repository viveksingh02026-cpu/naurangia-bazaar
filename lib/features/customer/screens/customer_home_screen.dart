import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _submitSearch() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) {
      context.go('/search');
    } else {
      context.go('/search?q=${Uri.encodeQueryComponent(q)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final settings = ref.watch(publicSettingsProvider).value;
    final shopsAsync = ref.watch(publicShopsProvider);
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final productsAsync = ref.watch(publicProductsProvider);

    final shops = shopsAsync.value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};
    final categories = categoriesAsync.value ?? const <MarketCategory>[];
    final allProducts = productsAsync.value ?? const <Product>[];

    // Only expose products belonging to approved, active shops.
    final visibleProducts = allProducts
        .where((p) => p.isActive && !p.isModeratedBlocked && shopsById.containsKey(p.shopId))
        .toList();

    final productCountsByShop = <String, int>{};
    for (final p in visibleProducts) {
      productCountsByShop.update(p.shopId, (c) => c + 1, ifAbsent: () => 1);
    }

    final comparisons = PriceComparisonEngine.buildGroups(
      products: visibleProducts,
      shopsById: shopsById,
      onlyMultiShop: true,
    );
    final offerCountByKey = <String, int>{};
    final bestKeyPrice = <String, double>{};
    for (final g in PriceComparisonEngine.buildGroups(
      products: visibleProducts,
      shopsById: shopsById,
    )) {
      offerCountByKey[g.comparisonKey] = g.shopCount;
      bestKeyPrice[g.comparisonKey] = g.minPrice;
    }

    final noticeText = settings?.localizedNotice(strings.languageCode) ?? '';
    final isInitialLoading = shopsAsync.isLoading && productsAsync.isLoading;

    if (isInitialLoading) {
      return AppLoadingState(message: strings.loading);
    }

    if (shopsAsync.hasError && productsAsync.hasError) {
      return AppErrorState(
        message: strings.errorGeneric,
        retryLabel: strings.retry,
        onRetry: () {
          ref.invalidate(publicShopsProvider);
          ref.invalidate(publicProductsProvider);
          ref.invalidate(activeCategoriesProvider);
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(publicShopsProvider);
        ref.invalidate(publicProductsProvider);
        ref.invalidate(activeCategoriesProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFF4E6), Color(0xFFFFE4C4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.brandName,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  settings != null && !strings.isHindi
                      ? settings.tagline
                      : strings.tagline,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.locationSubtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onSubmitted: (_) => _submitSearch(),
                        decoration: InputDecoration(
                          hintText: strings.searchHint,
                          prefixIcon: const Icon(Icons.search_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _submitSearch,
                      child: Text(strings.search),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => context.go('/compare'),
                      icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                      label: Text(strings.comparePrices),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/shops'),
                      icon: const Icon(Icons.storefront_outlined, size: 18),
                      label: Text('${strings.browseAllShops} (${shops.length})'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.go('/basket'),
                      icon: const Icon(Icons.shopping_basket_outlined, size: 18),
                      label: Text(
                        ref.watch(basketItemCountProvider) > 0
                            ? '${strings.basket} (${ref.watch(basketItemCountProvider)})'
                            : strings.basket,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (noticeText.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.secondarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.campaign_outlined,
                    color: AppColors.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      noticeText,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          _SectionHeader(
            title: strings.browseCategories,
            actionLabel: strings.viewAll,
            onAction: () => context.go('/categories'),
          ),
          const SizedBox(height: 10),
          if (categories.isEmpty)
            Text(
              strings.noDataYet,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            )
          else
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  return ActionChip(
                    avatar: Icon(
                      categoryIconForKey(cat.iconKey),
                      size: 18,
                      color: AppColors.primary,
                    ),
                    label: Text(cat.localizedName(strings.languageCode)),
                    onPressed: () => context.go(
                      '/categories?id=${Uri.encodeQueryComponent(cat.categoryId)}',
                    ),
                  );
                },
              ),
            ),
          if (comparisons.isNotEmpty) ...[
            const SizedBox(height: 24),
            _SectionHeader(
              title: strings.compareAcrossShops,
              actionLabel: strings.viewAll,
              onAction: () => context.go('/compare'),
            ),
            const SizedBox(height: 10),
            ...comparisons.take(3).map(
                  (group) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        onTap: () => context.go(
                          '/products/${group.entries.first.product.productId}',
                        ),
                        title: Text(
                          '${group.brand} ${group.displayName} (${group.packLabel})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${group.shopCount} ${strings.storesOffering} • ${AppFormatters.formatPrice(group.minPrice)} – ${AppFormatters.formatPrice(group.maxPrice)}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 24),
          _SectionHeader(
            title: strings.approvedShops,
            actionLabel: strings.viewAll,
            onAction: () => context.go('/shops'),
          ),
          const SizedBox(height: 10),
          if (shops.isEmpty)
            AppEmptyState(
              icon: Icons.storefront_outlined,
              title: strings.noShopsFound,
              subtitle: strings.priceNote,
            )
          else
            ...shops.take(4).map(
                  (shop) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CustomerShopCard(
                      shop: shop,
                      productCount: productCountsByShop[shop.shopId] ?? 0,
                      strings: strings,
                      onTap: () => context.go('/shops/${shop.shopId}'),
                    ),
                  ),
                ),
          const SizedBox(height: 24),
          _SectionHeader(
            title: strings.latestUpdates,
            actionLabel: strings.viewAll,
            onAction: () => context.go('/search'),
          ),
          const SizedBox(height: 10),
          if (visibleProducts.isEmpty)
            AppEmptyState(
              icon: Icons.inventory_2_outlined,
              title: strings.noProductsFound,
              subtitle: strings.priceNote,
            )
          else
            ...visibleProducts.take(6).map((p) {
              final count = offerCountByKey[p.effectiveComparisonKey] ?? 1;
              final isBest = count > 1 &&
                  p.price == bestKeyPrice[p.effectiveComparisonKey] &&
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
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              strings.priceNote,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          if (kIsWeb) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => launchUrl(
                    Uri.parse('/app.apk'),
                    webOnlyWindowName: '_self',
                  ),
                  icon: const Icon(Icons.android_rounded, size: 18),
                  label: Text(
                    strings.isHindi
                        ? 'एंड्रॉइड ऐप (.apk) डाउनलोड करें'
                        : 'Download Android App (.apk)',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse('/download'),
                    webOnlyWindowName: '_self',
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  label: Text(
                    strings.isHindi ? 'ऐप QR पोस्टर देखें' : 'App Download QR',
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(
                  'https://naurangia-bazaar.cloud.run/privacy-policy',
                ),
                mode: kIsWeb
                    ? LaunchMode.platformDefault
                    : LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.privacy_tip_outlined, size: 17),
              label: Text(
                strings.isHindi ? 'गोपनीयता नीति (Privacy Policy)' : 'Privacy Policy',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}
