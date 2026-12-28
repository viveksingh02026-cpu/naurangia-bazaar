import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/naurangia_logo.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';
import 'package:naurangia_bazaar/features/customer/widgets/community_discovery_widgets.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  final _searchCtrl = TextEditingController();
  final _bannerPageCtrl = PageController();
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

  Future<void> _showFilterSheet({
    required BuildContext context,
    required List<MarketArea> areas,
    required List<MarketCategory> categories,
    required String selectedAreaId,
    required bool useCdnCatalog,
    required AppStrings strings,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.selectArea,
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!useCdnCatalog)
                      ChoiceChip(
                        label: Text(strings.allAreas),
                        selected: selectedAreaId == 'all',
                        onSelected: (_) {
                          ref
                              .read(selectedAreaIdProvider.notifier)
                              .select('all');
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                    for (final area in areas)
                      ChoiceChip(
                        label: Text(area.localizedName(strings.languageCode)),
                        selected: selectedAreaId == area.areaId,
                        onSelected: (_) {
                          ref
                              .read(selectedAreaIdProvider.notifier)
                              .select(area.areaId);
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                  ],
                ),
                if (categories.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    strings.browseCategories,
                    style: Theme.of(sheetCtx)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final cat in categories.take(8))
                        ActionChip(
                          avatar: Icon(
                            categoryIconForKey(cat.iconKey),
                            size: 16,
                            color: AppColors.primary,
                          ),
                          label: Text(cat.localizedName(strings.languageCode)),
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            context.go('/categories?id=${cat.categoryId}');
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      _submitSearch();
                    },
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: Text(strings.search),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final useCdnCatalog = ref.watch(useCdnCatalogProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final settings = ref.watch(publicSettingsProvider).value;
    final areasAsync = ref.watch(activeAreasProvider);
    final areas = areasAsync.value ?? const <MarketArea>[];
    final rawBanners =
        ref.watch(activeBannersProvider).value ?? const <AdBanner>[];
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final selectedArea =
        areas.where((a) => a.areaId == selectedAreaId).firstOrNull;
    final controls = ref.watch(uiControlsProvider).value ??
        UiControlsConfig.defaults();
    final banners = rawBanners
        .where((b) =>
            b.areaId.isEmpty ||
            b.areaId == 'all' ||
            selectedAreaId == 'all' ||
            b.areaId == selectedAreaId)
        .toList(growable: false);
    final needsAreaSelection =
        useCdnCatalog && (selectedAreaId.isEmpty || selectedAreaId == 'all');
    final ordersEnabled = ref.watch(enableOrdersProvider) &&
        controls.customer.enableCartCheckout;
    final ratingsByShop = ref.watch(shopRatingsByShopIdProvider);
    final basketMap = ref.watch(basketByProductIdProvider);

    final shopsAsync = ref.watch(publicShopsProvider);
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final productsAsync = ref.watch(publicProductsProvider);

    final allShops = shopsAsync.value ?? const <Shop>[];
    final areaFilteredShops = selectedAreaId == 'all'
        ? allShops
        : allShops.where((s) => s.areaId == selectedAreaId).toList();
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

    final featuredProducts =
        showcaseProducts.where((p) => p.isFeatured).take(10).toList();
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

    final isInitialLoading = (needsAreaSelection && areasAsync.isLoading) ||
        (!needsAreaSelection && shopsAsync.isLoading && productsAsync.isLoading);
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
    final showHeroSlide = controls.isFeatureEnabled(
      'customer.hero_banner',
      areaId: selectedAreaId,
    );
    final totalBannerSlides = (showHeroSlide ? 1 : 0) + banners.length;
    final visibleDotCount = totalBannerSlides == 0
        ? 0
        : (showHeroSlide && banners.isEmpty ? 5 : totalBannerSlides);

    return RefreshIndicator(
      onRefresh: () async {
        await refreshCustomerCatalog(ref);
        if (!ref.read(useCdnCatalogProvider)) {
          ref.invalidate(publicSettingsProvider);
        }
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          // 1. Search Bar & Filter Button
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A1C1917),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 14),
                      const Icon(
                        Icons.search_rounded,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onSubmitted: (_) => _submitSearch(),
                          textInputAction: TextInputAction.search,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: strings.homeSearchHint,
                            hintStyle: const TextStyle(
                              color: Color(0xFF6B7280),
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _showFilterSheet(
                  context: context,
                  areas: areas,
                  categories: categories,
                  selectedAreaId: selectedAreaId,
                  useCdnCatalog: useCdnCatalog,
                  strings: strings,
                ),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A1C1917),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: AppColors.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),

          // 2. Main Promotional Banner & Carousel Indicators
          if ((selectedArea?.bannerEnabled ?? true) &&
              totalBannerSlides > 0 &&
              controls.isFeatureEnabled(
                'customer.banners',
                areaId: selectedAreaId,
              )) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final bannerHeight =
                    (constraints.maxWidth / 2.02).clamp(174.0, 206.0);
                return Container(
                  height: bannerHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppShadows.soft,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          controller: _bannerPageCtrl,
                          itemCount: totalBannerSlides,
                          onPageChanged: (i) =>
                              setState(() => _bannerIndex = i),
                          itemBuilder: (context, idx) {
                            if (showHeroSlide && idx == 0) {
                              return _HeroPromoBannerSlide(
                                strings: strings,
                                onShopNow: () => context.go('/shops'),
                              );
                            }
                            final bannerIdx = showHeroSlide ? idx - 1 : idx;
                            final banner = banners[bannerIdx];
                            return _FirestorePromoBannerSlide(
                              banner: banner,
                              strings: strings,
                              onTap: () => _handleBannerTap(banner),
                            );
                          },
                        ),
                        if (visibleDotCount > 1)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 8,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(visibleDotCount, (i) {
                                final active =
                                    (_bannerIndex % visibleDotCount) == i;
                                return GestureDetector(
                                  onTap: () {
                                    if (i < totalBannerSlides) {
                                      _bannerPageCtrl.animateToPage(
                                        i,
                                        duration:
                                            const Duration(milliseconds: 280),
                                        curve: Curves.easeOut,
                                      );
                                    }
                                  },
                                  child: Container(
                                    width: active ? 9 : 7,
                                    height: active ? 9 : 7,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: active
                                          ? Colors.white.withValues(alpha: 0.25)
                                          : Colors.white.withValues(alpha: 0.88),
                                      border: active
                                          ? Border.all(
                                              color: Colors.white,
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],

          // 3. Six Category Cards
          FeatureGate(
            featureKey: 'customer.categories',
            areaId: selectedAreaId,
            child: Column(
              children: [
                const SizedBox(height: 12),
                _SixCategoryRow(
                  categories: categories,
                  isLoading: categoriesAsync.isLoading,
                  strings: strings,
                  onSelectCategory: (catId) {
                    if (catId == null) {
                      context.go('/categories');
                    } else {
                      context.go('/categories?id=$catId');
                    }
                  },
                ),
              ],
            ),
          ),

          // 4. First-time Area Picker (CDN mode: load only chosen area)
          if (needsAreaSelection) ...[
            const SizedBox(height: 16),
            _FirstTimeAreaPromptCard(
              areas: areas,
              strings: strings,
              onSelectArea: (areaId) =>
                  ref.read(selectedAreaIdProvider.notifier).select(areaId),
            ),
          ] else ...[
            // Trending Products Heading & View All
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.trendingProducts,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => context.go('/search'),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          strings.viewAll,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 5. Three Product Cards
            const SizedBox(height: 10),
            if (trendingProducts.isEmpty)
              AppEmptyState(
                icon: Icons.inventory_2_outlined,
                title: strings.noProductsFound,
                subtitle: strings.priceNote,
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 16) / 3;
                  final displayCount = trendingProducts.length.clamp(1, 9);
                  return SizedBox(
                    height: 204,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: displayCount,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final product = trendingProducts[idx];
                        final shop = shopsById[product.shopId];
                        final rating = ratingsByShop[product.shopId];
                        final inCartQty =
                            basketMap[product.productId]?.quantityCount ?? 0;
                        return SizedBox(
                          width: cardWidth,
                          child: _ReferenceTrendingProductCard(
                            index: idx,
                            product: product,
                            shop: shop,
                            ratingAvg: rating?.avg ?? shop?.ratingAvg ?? 0,
                            ratingCount:
                                rating?.count ?? shop?.ratingCount ?? 0,
                            inCartQty: inCartQty,
                            showAddToCart: ordersEnabled,
                            strings: strings,
                            onTap: () =>
                                context.push('/products/${product.productId}'),
                            onAddToCart: () => addProductToUserBasket(
                              context: context,
                              ref: ref,
                              product: product,
                              shop: shop,
                              strings: strings,
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
          ],

          // 6. Special Offer Promotional Banner
          if (controls.isFeatureEnabled(
            'customer.seller_upgrade_banner',
            areaId: selectedAreaId,
          )) ...[
            const SizedBox(height: 12),
            _SpecialOfferBanner(
              strings: strings,
              customTitle: controls.customer.sellerUpgradeBannerTitle,
              customSubtitle: controls.customer.sellerUpgradeBannerSubtitle,
              onJoinNow: () {
                if (profile != null && profile.isVerifiedSeller) {
                  context.go('/seller');
                } else {
                  context.go('/login');
                }
              },
            ),
          ],

          // 7. Existing dynamic sections preserved below the fold
          if (noticeText.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.secondarySoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.secondaryDark.withValues(alpha: 0.35),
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

          if (areas.isNotEmpty &&
              !needsAreaSelection &&
              controls.customer.enableAreaSwitcher) ...[
            const SizedBox(height: 18),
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
                  if (!useCdnCatalog)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: const Icon(Icons.public_rounded, size: 16),
                        label: Text(strings.allAreas),
                        selected: selectedAreaId == 'all',
                        onSelected: (_) => ref
                            .read(selectedAreaIdProvider.notifier)
                            .select('all'),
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
          ],

          FeatureGate(
            featureKey: 'customer.spotlight',
            areaId: selectedAreaId,
            child: const DailySpotlightSection(),
          ),
          FeatureGate(
            featureKey: 'customer.stories',
            areaId: selectedAreaId,
            child: const SellerStoriesStrip(),
          ),

          if (!needsAreaSelection) ...[
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.featuredProductsSection,
              actionLabel: strings.comparePrices,
              actionIcon: Icons.compare_arrows_rounded,
              onAction: () => context.go('/compare'),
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

            if (comparisons.isNotEmpty) ...[
              const SizedBox(height: 22),
              SectionHeader(
                title: strings.compareAcrossShops,
                actionLabel: strings.viewAll,
                onAction: () => context.go('/compare'),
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
                    onTap: () => context.push(
                        '/products/${group.entries.first.product.productId}'),
                  ),
                ),
            ],

            const SizedBox(height: 22),
            SectionHeader(
              title: strings.nearbyShops,
              actionLabel: strings.viewAll,
              onAction: () => context.go('/shops'),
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

            if (recommendedProducts.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionHeader(title: strings.recommendedForYou),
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
          ],

          FeatureGate(
            featureKey: 'customer.updates',
            areaId: selectedAreaId,
            child: const LocalUpdatesHomeSection(),
          ),
          const CompactHowToUseCard(),

          if (kIsWeb) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse('/download'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.android_rounded, size: 18),
              label: const Text('Download Naurangia Bazaar Android App'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroPromoBannerSlide extends StatelessWidget {
  const _HeroPromoBannerSlide({
    required this.strings,
    required this.onShopNow,
  });

  final AppStrings strings;
  final VoidCallback onShopNow;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onShopNow,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1344x756 background with locked phone-screen logo overlay
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.cover,
              alignment: Alignment.center,
              child: SizedBox(
                width: 1344,
                height: 756,
                child: Stack(
                  children: [
                    Image.asset(
                      'assets/images/hero_banner_bg.jpg',
                      width: 1344,
                      height: 756,
                      fit: BoxFit.cover,
                    ),
                    // Naurangia Bazaar branding locked onto the phone screen
                    Positioned(
                      left: 716,
                      top: 238,
                      width: 215,
                      height: 225,
                      child: Transform.rotate(
                        angle: -0.265,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            NaurangiaBagIcon(size: 86),
                            SizedBox(height: 6),
                            Text(
                              'Naurangia',
                              style: TextStyle(
                                fontSize: 29,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                                height: 0.98,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              'Bazaar',
                              style: TextStyle(
                                fontSize: 29,
                                fontWeight: FontWeight.w800,
                                color: AppColors.secondary,
                                height: 1.02,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Smooth left purple gradient so left typography stays high-contrast
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF420898),
                  Color(0xEB5710C2),
                  Color(0x995B10B5),
                  Color(0x005B10B5),
                ],
                stops: [0.0, 0.36, 0.52, 0.68],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),

          // Top-right tilted Hindi badge
          Positioned(
            top: 12,
            right: 8,
            child: Transform.rotate(
              angle: -0.14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF540CA8), Color(0xFF7B2AE8)],
                  ),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.45),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Text(
                  'स्थानीय बाज़ार\nअब डिजिटल !',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    height: 1.12,
                  ),
                ),
              ),
            ),
          ),

          // Left hero text & lime CTA
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 140, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    strings.localShoppingApp,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.brandTitleFirst,
                  maxLines: 1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 0.98,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  strings.brandTitleSecond,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.lime,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 1.02,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.heroBannerSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.96),
                    fontSize: 11.2,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
                const Spacer(),
                Container(
                  height: 30,
                  padding: const EdgeInsets.fromLTRB(13, 0, 4, 0),
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings.shopNow,
                        style: const TextStyle(
                          color: Color(0xFF111827),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: Color(0xFF111827),
                          size: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FirestorePromoBannerSlide extends StatelessWidget {
  const _FirestorePromoBannerSlide({
    required this.banner,
    required this.strings,
    required this.onTap,
  });

  final AdBanner banner;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (banner.imageUrl.trim().isNotEmpty)
            BazaarImage(
              imageUrl: banner.imageUrl,
              borderRadius: 0,
              fit: BoxFit.cover,
              fallbackIcon: Icons.local_offer_rounded,
            )
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF420898), Color(0xFF6B18DF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF3E0888).withValues(alpha: 0.88),
                  const Color(0xFF3E0888).withValues(alpha: 0.25),
                ],
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (banner.badgeText.trim().isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      banner.badgeText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  banner.localizedTitle(strings.languageCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                if (banner.localizedSubtitle(strings.languageCode).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      banner.localizedSubtitle(strings.languageCode),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryVisualSpec {
  const _CategoryVisualSpec({
    required this.labelEn,
    required this.labelHi,
    required this.icon,
    required this.bgColor,
    required this.iconColor,
  });

  final String labelEn;
  final String labelHi;
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
}

class _SixCategoryRow extends StatelessWidget {
  const _SixCategoryRow({
    required this.categories,
    this.isLoading = false,
    required this.strings,
    required this.onSelectCategory,
  });

  final List<MarketCategory> categories;
  final bool isLoading;
  final AppStrings strings;
  final ValueChanged<String?> onSelectCategory;

  static Color? _parseHexColor(String raw) {
    final clean = raw.trim().replaceFirst('#', '');
    if (clean.length != 6) return null;
    final parsed = int.tryParse(clean, radix: 16);
    if (parsed == null) return null;
    return Color(0xFF000000 | parsed);
  }

  static const List<_CategoryVisualSpec> _defaultSpecs = [
    _CategoryVisualSpec(
      labelEn: 'Kirana\n& Grocery',
      labelHi: 'किराना\nव राशन',
      icon: Icons.shopping_basket_rounded,
      bgColor: Color(0xFFE4F7F0),
      iconColor: Color(0xFF16A34A),
    ),
    _CategoryVisualSpec(
      labelEn: 'Fashion\n& Wear',
      labelHi: 'फैशन\nव कपड़े',
      icon: Icons.checkroom_rounded,
      bgColor: Color(0xFFEFEAFE),
      iconColor: Color(0xFF5B10B5),
    ),
    _CategoryVisualSpec(
      labelEn: 'Mobiles\n& Electronics',
      labelHi: 'मोबाइल\nव इलेक्ट्रॉनिक्स',
      icon: Icons.smartphone_rounded,
      bgColor: Color(0xFFE8EFFD),
      iconColor: Color(0xFF1D4ED8),
    ),
    _CategoryVisualSpec(
      labelEn: 'Home\n& Kitchen',
      labelHi: 'होम\nव किचन',
      icon: Icons.home_rounded,
      bgColor: Color(0xFFFCEFE4),
      iconColor: Color(0xFFEA580C),
    ),
    _CategoryVisualSpec(
      labelEn: 'Tools\n& Hardware',
      labelHi: 'टूल्स\nव हार्डवेयर',
      icon: Icons.handyman_rounded,
      bgColor: Color(0xFFEFEAFE),
      iconColor: Color(0xFF5B10B5),
    ),
  ];

  static _CategoryVisualSpec _specForCategory(
    MarketCategory cat,
    int fallbackIndex,
  ) {
    final key = cat.iconKey.trim().toLowerCase();
    final name = cat.nameEn.trim().toLowerCase();
    if (key.contains('grocery') ||
        key.contains('kirana') ||
        name.contains('grocery') ||
        name.contains('kirana')) {
      return _defaultSpecs[0];
    }
    if (key.contains('fashion') ||
        key.contains('cloth') ||
        name.contains('fashion') ||
        name.contains('wear')) {
      return _defaultSpecs[1];
    }
    if (key.contains('mobile') ||
        key.contains('phone') ||
        key.contains('electron') ||
        name.contains('mobile') ||
        name.contains('electron')) {
      return _defaultSpecs[2];
    }
    if (key.contains('home') ||
        key.contains('kitchen') ||
        name.contains('home') ||
        name.contains('kitchen')) {
      return _defaultSpecs[3];
    }
    if (key.contains('tool') ||
        key.contains('hardware') ||
        name.contains('tool') ||
        name.contains('hardware')) {
      return _defaultSpecs[4];
    }
    return _defaultSpecs[fallbackIndex % _defaultSpecs.length];
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading && categories.isEmpty) {
      return Row(
        children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              child: Container(
                height: 86,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Container(
                      height: 41,
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F0F7),
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    }

    final sortedCategories = List<MarketCategory>.from(categories)
      ..sort((a, b) {
        final orderCmp = a.sortOrder.compareTo(b.sortOrder);
        return orderCmp != 0 ? orderCmp : a.nameEn.compareTo(b.nameEn);
      });

    final dynamicTop5 = sortedCategories.take(5).toList(growable: false);
    final slots = dynamicTop5.isNotEmpty
        ? <({
            String label,
            IconData icon,
            String imageUrl,
            Color bgColor,
            Color iconColor,
            String? categoryId,
          })>[
            for (var idx = 0; idx < dynamicTop5.length; idx++)
              () {
                final cat = dynamicTop5[idx];
                final spec = _specForCategory(cat, idx);
                final mappedIcon = categoryIconForKey(cat.iconKey);
                final customBg = _parseHexColor(cat.bgColorHex);
                return (
                  label: cat.localizedName(strings.languageCode),
                  icon: mappedIcon == Icons.category_rounded
                      ? spec.icon
                      : mappedIcon,
                  imageUrl: cat.imageUrl.trim(),
                  bgColor: customBg ?? spec.bgColor,
                  iconColor: spec.iconColor,
                  categoryId: cat.categoryId as String?,
                );
              }(),
            (
              label: strings.moreCategoriesLabel,
              icon: Icons.grid_view_rounded,
              imageUrl: '',
              bgColor: const Color(0xFFEFEAFE),
              iconColor: AppColors.primary,
              categoryId: null as String?,
            ),
          ]
        : List.generate(6, (idx) {
            if (idx == 5) {
              return (
                label: strings.moreCategoriesLabel,
                icon: Icons.grid_view_rounded,
                imageUrl: '',
                bgColor: const Color(0xFFEFEAFE),
                iconColor: AppColors.primary,
                categoryId: null as String?,
              );
            }
            final fallback = _defaultSpecs[idx];
            return (
              label: strings.isHindi ? fallback.labelHi : fallback.labelEn,
              icon: fallback.icon,
              imageUrl: '',
              bgColor: fallback.bgColor,
              iconColor: fallback.iconColor,
              categoryId: null as String?,
            );
          });

    return Row(
      children: [
        for (int i = 0; i < slots.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onSelectCategory(slots[i].categoryId),
              child: Container(
                height: 86,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x081C1917),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      height: 41,
                      margin: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                      decoration: BoxDecoration(
                        color: slots[i].bgColor,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: slots[i].imageUrl.isNotEmpty
                          ? BazaarImage(
                              imageUrl: slots[i].imageUrl,
                              width: double.infinity,
                              height: 41,
                              borderRadius: 9,
                              fit: BoxFit.cover,
                              fallbackIcon: slots[i].icon,
                            )
                          : Icon(
                              slots[i].icon,
                              color: slots[i].iconColor,
                              size: 22,
                            ),
                    ),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            slots[i].label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 9.2,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                              height: 1.12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ReferenceTrendingProductCard extends StatelessWidget {
  const _ReferenceTrendingProductCard({
    required this.index,
    required this.product,
    required this.shop,
    required this.ratingAvg,
    required this.ratingCount,
    required this.inCartQty,
    this.showAddToCart = true,
    required this.strings,
    required this.onTap,
    required this.onAddToCart,
  });

  final int index;
  final Product product;
  final Shop? shop;
  final double ratingAvg;
  final int ratingCount;
  final int inCartQty;
  final bool showAddToCart;
  final AppStrings strings;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;

  @override
  Widget build(BuildContext context) {
    final (String badgeText, Color badgeColor) = switch (index % 3) {
      0 => (strings.bestSellerBadge, AppColors.primary),
      1 => (strings.trendingBadge, AppColors.secondaryDark),
      _ => (strings.popularBadge, AppColors.primary),
    };

    final outOfStock = product.stockStatus == StockStatus.outOfStock;
    final hasRating = ratingCount > 0 || ratingAvg > 0;
    final displayTitle = product.brand.trim().isNotEmpty
        ? '${product.brand.trim()} ${product.localizedName(strings.languageCode)}'
        : product.localizedName(strings.languageCode);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A1C1917),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(7, 14, 7, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: SizedBox(
                        height: 76,
                        width: double.infinity,
                        child: BazaarImage(
                          imageUrl: product.imageUrl,
                          width: double.infinity,
                          height: 76,
                          borderRadius: 8,
                          fit: BoxFit.contain,
                          fallbackIcon: Icons.shopping_bag_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                        height: 1.15,
                      ),
                    ),
                    Text(
                      '(${product.formattedPack})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF374151),
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (hasRating)
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              ratingCount > 0
                                  ? '${ratingAvg.toStringAsFixed(1)} (${AppFormatters.formatReviewCount(ratingCount)})'
                                  : ratingAvg.toStringAsFixed(1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9.8,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        shop?.localizedName(strings.languageCode) ??
                            strings.stockLabel(product.stockStatus),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              AppFormatters.formatPriceWithDecimals(
                                product.price,
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ),
                        if (showAddToCart) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: outOfStock ? null : onAddToCart,
                            child: Container(
                              width: 27,
                              height: 27,
                              decoration: BoxDecoration(
                                color: outOfStock
                                    ? AppColors.textSecondary
                                    : AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: inCartQty > 0
                                  ? Center(
                                      child: Text(
                                        '$inCartQty',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.shopping_cart_rounded,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 5,
                left: 5,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8.8,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecialOfferBanner extends StatelessWidget {
  const _SpecialOfferBanner({
    required this.strings,
    required this.onJoinNow,
    this.customTitle = '',
    this.customSubtitle = '',
  });

  final AppStrings strings;
  final VoidCallback onJoinNow;
  final String customTitle;
  final String customSubtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 124,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppShadows.soft,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onJoinNow,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Deep purple base
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF390691), Color(0xFF6314D0)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                ),

                // Right-aligned 3D shopfront illustration
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 245,
                  child: ClipRect(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                      child: Image.asset(
                        'assets/images/special_offer_bg.jpg',
                        width: 1344,
                        height: 756,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),

                // Smooth left-to-right purple blend over shopfront left edge
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF3A0693),
                        Color(0xF54E0CB8),
                        Color(0x885810C6),
                        Color(0x005810C6),
                      ],
                      stops: [0.0, 0.44, 0.58, 0.72],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                ),

                // Right overlapping "Save 20%" purple badge
                Positioned(
                  right: 8,
                  bottom: 10,
                  child: Transform.rotate(
                    angle: -0.06,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7B2AE8), Color(0xFF540CA8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            strings.isHindi ? 'बचत' : 'Save',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                            ),
                          ),
                          const Text(
                            '20%',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Left text & Join Now CTA
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 11, 130, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          strings.specialOfferLabel,
                          style: const TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        customTitle.trim().isNotEmpty
                            ? customTitle.trim()
                            : strings.upgradeYourShop,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        customSubtitle.trim().isNotEmpty
                            ? customSubtitle.trim()
                            : strings.growYourBusiness,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 10.2,
                          fontWeight: FontWeight.w500,
                          height: 1.15,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        height: 29,
                        padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              strings.joinNow,
                              style: const TextStyle(
                                color: Color(0xFF111827),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Container(
                              width: 21,
                              height: 21,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.arrow_forward_rounded,
                                color: Color(0xFF111827),
                                size: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FirstTimeAreaPromptCard extends StatelessWidget {
  const _FirstTimeAreaPromptCard({
    required this.areas,
    required this.strings,
    required this.onSelectArea,
  });

  final List<MarketArea> areas;
  final AppStrings strings;
  final ValueChanged<String> onSelectArea;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.selectArea,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings.isHindi
                            ? 'सिर्फ आपके क्षेत्र की दुकानें और दाम दिखाने के लिए अपना क्षेत्र चुनें।'
                            : 'Pick your area once to load only nearby shops and prices.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (areas.isEmpty)
              Text(
                strings.loading,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final area in areas)
                    FilledButton.tonalIcon(
                      onPressed: () => onSelectArea(area.areaId),
                      icon: const Icon(Icons.location_on_rounded, size: 17),
                      label: Text(area.localizedName(strings.languageCode)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
