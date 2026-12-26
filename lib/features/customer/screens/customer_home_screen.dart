import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/features/customer/widgets/community_discovery_widgets.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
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
  final _bannerPageCtrl = PageController(viewportFraction: 0.94);
  int _bannerIndex = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _bannerPageCtrl.dispose();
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

  void _handleBannerTap(AdBanner banner) {
    switch (banner.targetType) {
      case BannerTargetType.category:
        if (banner.targetId.isNotEmpty) {
          context.go('/categories?id=${Uri.encodeQueryComponent(banner.targetId)}');
          return;
        }
        context.go('/categories');
      case BannerTargetType.shop:
        if (banner.targetId.isNotEmpty) {
          context.push('/shops/${banner.targetId}');
          return;
        }
        context.go('/shops');
      case BannerTargetType.search:
        final query = banner.targetId.isNotEmpty ? banner.targetId : banner.title;
        context.go('/search?q=${Uri.encodeQueryComponent(query)}');
      case BannerTargetType.none:
        context.go('/shops');
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final settings = ref.watch(publicSettingsProvider).value;
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final banners = ref.watch(activeBannersProvider).value ?? const <AdBanner>[];
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final ratingsByShop = ref.watch(shopRatingsByShopIdProvider);

    final shopsAsync = ref.watch(publicShopsProvider);
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final productsAsync = ref.watch(publicProductsProvider);

    final allShops = shopsAsync.value ?? const <Shop>[];
    final areaFilteredShops = selectedAreaId == 'all'
        ? allShops
        : allShops.where((s) => s.areaId == selectedAreaId).toList();
    // Keep nearby list non-empty when selected area has no shops yet, clearly noting fallback.
    final nearbyShops =
        areaFilteredShops.isNotEmpty ? areaFilteredShops : allShops;
    final shopsById = {for (final s in allShops) s.shopId: s};

    final categories = categoriesAsync.value ?? const <MarketCategory>[];
    final allProducts = productsAsync.value ?? const <Product>[];

    final visibleProducts = allProducts
        .where((p) => p.isPubliclyVisible && shopsById.containsKey(p.shopId))
        .toList();

    final areaProducts = selectedAreaId == 'all'
        ? visibleProducts
        : visibleProducts
            .where((p) => shopsById[p.shopId]?.areaId == selectedAreaId)
            .toList();
    final showcaseProducts =
        areaProducts.isNotEmpty ? areaProducts : visibleProducts;

    final productCountsByShop = <String, int>{};
    for (final p in visibleProducts) {
      productCountsByShop.update(p.shopId, (c) => c + 1, ifAbsent: () => 1);
    }

    final comparisons = PriceComparisonEngine.buildGroups(
      products: visibleProducts,
      shopsById: shopsById,
      onlyMultiShop: true,
    );
    final bestKeyPrice = <String, double>{};
    for (final g in PriceComparisonEngine.buildGroups(
      products: visibleProducts,
      shopsById: shopsById,
    )) {
      bestKeyPrice[g.comparisonKey] = g.minPrice;
    }

    final featuredProducts = showcaseProducts
        .where((p) => p.isFeatured)
        .take(10)
        .toList();
    final effectiveFeatured = featuredProducts.isNotEmpty
        ? featuredProducts
        : showcaseProducts.take(10).toList();

    final trendingProducts = List<Product>.from(showcaseProducts)
      ..sort((a, b) {
        final orderCmp = b.orderCount.compareTo(a.orderCount);
        if (orderCmp != 0) return orderCmp;
        return b.discountPercent.compareTo(a.discountPercent);
      });

    final recommendedProducts = List<Product>.from(showcaseProducts)
      ..sort((a, b) => b.discountPercent.compareTo(a.discountPercent));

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

    final noticeText = settings?.localizedNotice(strings.languageCode) ?? '';

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(publicShopsProvider);
        ref.invalidate(publicProductsProvider);
        ref.invalidate(activeCategoriesProvider);
        ref.invalidate(activeBannersProvider);
        ref.invalidate(activeAreasProvider);
        ref.invalidate(dailySpotlightProvider);
        ref.invalidate(sellerStoriesProvider);
        ref.invalidate(localUpdatesProvider);
        ref.invalidate(howToUseVideosProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
        children: [
          // 1 & 2 & 3. Search Bar Row with Purple Search Button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _submitSearch(),
                    decoration: InputDecoration(
                      hintText: strings.searchHint,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(5),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _submitSearch,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: AppColors.purpleGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.search_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (noticeText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.secondarySoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.secondary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.campaign_rounded,
                    color: AppColors.inStock,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      noticeText,
                      style: const TextStyle(
                        color: AppColors.inStock,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 4. Product Categories Horizontal Icons
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  strings.browseCategories,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/categories'),
                child: Text(strings.viewAll),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (categories.isEmpty)
            const SizedBox.shrink()
          else
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final c = categories[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.go('/categories?id=${c.categoryId}'),
                    child: SizedBox(
                      width: 78,
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Icon(
                              categoryIconForKey(c.iconKey),
                              color: AppColors.primary,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            c.localizedName(strings.languageCode),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          // 5. Area-wise Shop Selection Pills
          const SizedBox(height: 14),
          Text(
            strings.selectArea,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: const Icon(Icons.public_rounded, size: 16),
                    label: Text(strings.allAreas),
                    selected: selectedAreaId == 'all',
                    onSelected: (_) =>
                        ref.read(selectedAreaIdProvider.notifier).select('all'),
                  ),
                ),
                for (final area in areas)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        Icons.location_on_rounded,
                        size: 16,
                        color: selectedAreaId == area.areaId
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      label: Text(area.localizedName(strings.languageCode)),
                      selected: selectedAreaId == area.areaId,
                      onSelected: (_) => ref
                          .read(selectedAreaIdProvider.notifier)
                          .select(area.areaId),
                    ),
                  ),
              ],
            ),
          ),

          // 6. Promotional Advertisement Banner Slider
          const SizedBox(height: 16),
          if (banners.isNotEmpty) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final bannerHeight =
                    (constraints.maxWidth / 2.85).clamp(125.0, 138.0);
                return SizedBox(
                  height: bannerHeight,
                  child: PageView.builder(
                    controller: _bannerPageCtrl,
                    itemCount: banners.length,
                    onPageChanged: (i) => setState(() => _bannerIndex = i),
                    itemBuilder: (context, idx) {
                      final banner = banners[idx];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _handleBannerTap(banner),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (banner.imageUrl.trim().isNotEmpty)
                                  BazaarImage(
                                    imageUrl: banner.imageUrl,
                                    borderRadius: 14,
                                    fit: BoxFit.cover,
                                    fallbackIcon: Icons.local_offer_rounded,
                                  )
                                else
                                  Container(
                                    decoration: const BoxDecoration(
                                      gradient: AppColors.purpleGradient,
                                    ),
                                  ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppColors.primaryDark
                                            .withValues(alpha: 0.85),
                                        AppColors.primaryDark
                                            .withValues(alpha: 0.2),
                                      ],
                                      begin: Alignment.bottomLeft,
                                      end: Alignment.topRight,
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (banner.badgeText.trim().isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.secondary,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            banner.badgeText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 4),
                                      Text(
                                        banner.localizedTitle(
                                          strings.languageCode,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      if (banner
                                          .localizedSubtitle(
                                            strings.languageCode,
                                          )
                                          .isNotEmpty)
                                        Text(
                                          banner.localizedSubtitle(
                                            strings.languageCode,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.9),
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            if (banners.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    banners.length,
                    (i) => Container(
                      width: _bannerIndex == i ? 18 : 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: _bannerIndex == i
                            ? AppColors.primary
                            : AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
          ] else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: AppColors.purpleGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.secondary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            strings.isHindi
                                ? 'नौरंगिया बाज़ार • डिजिटल मार्केट'
                                : 'NAURANGIA BAZAAR LIVE',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          strings.isHindi
                              ? 'नौरंगिया बाज़ार अब आपके शहर में!'
                              : 'Shop Local, Compare Prices & Order Fast!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.primary,
                              ),
                              onPressed: () => context.go('/compare'),
                              icon: const Icon(Icons.compare_arrows_rounded, size: 17),
                              label: Text(strings.comparePrices),
                            ),
                            if (kIsWeb)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
                                onPressed: () => launchUrl(
                                  Uri.parse('/download'),
                                  mode: LaunchMode.externalApplication,
                                ),
                                icon: const Icon(Icons.android_rounded, size: 17),
                                label: const Text('Get App'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          const DailySpotlightSection(),
          const SellerStoriesStrip(),

          // 7. Featured Products Section
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  strings.featuredProductsSection,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.go('/compare'),
                icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                label: Text(strings.comparePrices),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (effectiveFeatured.isEmpty)
            AppEmptyState(
              icon: Icons.inventory_2_outlined,
              title: strings.noProductsFound,
              subtitle: strings.priceNote,
            )
          else
            SizedBox(
              height: 244,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: effectiveFeatured.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final p = effectiveFeatured[idx];
                  final shop = shopsById[p.shopId];
                  final isBest =
                      p.price == bestKeyPrice[p.effectiveComparisonKey] &&
                          p.stockStatus != StockStatus.outOfStock;
                  return SizedBox(
                    width: 166,
                    child: CustomerGridProductCard(
                      product: p,
                      shop: shop,
                      strings: strings,
                      isBestPrice: isBest,
                      onTap: () => context.push('/products/${p.productId}'),
                    ),
                  );
                },
              ),
            ),

          // Multi-Shop Price Comparison Highlight
          if (comparisons.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    strings.compareAcrossShops,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/compare'),
                  child: Text(strings.viewAll),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final group in comparisons.take(3))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(
                      Icons.compare_arrows_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    '${group.brand} ${group.displayName} (${group.packLabel})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${strings.lowestPrice}: ${AppFormatters.formatPrice(group.minPrice)} • ${group.shopCount} ${strings.storesOffering}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      context.push('/products/${group.entries.first.product.productId}'),
                ),
              ),
          ],

          // 8. Trending Products Section
          if (trendingProducts.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    strings.trendingProducts,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/search'),
                  child: Text(strings.viewAll),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 244,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: trendingProducts.take(8).length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final p = trendingProducts[idx];
                  final shop = shopsById[p.shopId];
                  return SizedBox(
                    width: 166,
                    child: CustomerGridProductCard(
                      product: p,
                      shop: shop,
                      strings: strings,
                      onTap: () => context.push('/products/${p.productId}'),
                    ),
                  );
                },
              ),
            ),
          ],

          // 9. Nearby Shops Section
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  strings.nearbyShops,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/shops'),
                child: Text(strings.viewAll),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (nearbyShops.isEmpty)
            AppEmptyState(
              icon: Icons.storefront_outlined,
              title: strings.noShopsFound,
            )
          else
            for (final shop in nearbyShops.take(4)) ...[
              CustomerShopCard(
                shop: shop,
                strings: strings,
                productCount: productCountsByShop[shop.shopId] ?? 0,
                ratingAvg: ratingsByShop[shop.shopId]?.avg,
                ratingCount: ratingsByShop[shop.shopId]?.count ?? 0,
                onTap: () => context.push('/shops/${shop.shopId}'),
              ),
              const SizedBox(height: 10),
            ],

          // 10. Product Recommendations Grid
          if (recommendedProducts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              strings.recommendedForYou,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 900
                    ? 4
                    : (constraints.maxWidth >= 600 ? 3 : 2);
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: recommendedProducts.take(8).length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 244,
                  ),
                  itemBuilder: (context, idx) {
                    final p = recommendedProducts[idx];
                    return CustomerGridProductCard(
                      product: p,
                      shop: shopsById[p.shopId],
                      strings: strings,
                      isBestPrice:
                          p.price == bestKeyPrice[p.effectiveComparisonKey],
                      onTap: () => context.push('/products/${p.productId}'),
                    );
                  },
                );
              },
            ),
          ],
          const LocalUpdatesHomeSection(),
          const CompactHowToUseCard(),
        ],
      ),
    );
  }
}
