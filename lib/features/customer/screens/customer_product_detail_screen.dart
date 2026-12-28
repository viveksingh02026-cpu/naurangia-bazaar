import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';

class CustomerProductDetailScreen extends ConsumerWidget {
  const CustomerProductDetailScreen({
    super.key,
    required this.productId,
  });

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final productsAsync = ref.watch(publicProductsProvider);
    final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};

    if (productsAsync.isLoading) {
      return Scaffold(body: AppLoadingState(message: strings.loading));
    }

    final allProducts = productsAsync.value ?? const <Product>[];
    final product =
        allProducts.where((p) => p.productId == productId).firstOrNull;
    final shop = product != null ? shopsById[product.shopId] : null;

    if (product == null || shop == null) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.productDetails)),
        body: AppEmptyState(
          icon: Icons.inventory_2_outlined,
          title: strings.noProductsFound,
          action: FilledButton(
            onPressed: () => context.go('/'),
            child: Text(strings.home),
          ),
        ),
      );
    }

    final comparisonGroup = PriceComparisonEngine.groupForProduct(
      target: product,
      allProducts: allProducts,
      shopsById: shopsById,
    );

    final waNumber =
        shop.whatsapp.trim().isNotEmpty ? shop.whatsapp : shop.phone;
    final inquiryMessage =
        'Namaste ${shop.name}, is ${product.brand} ${product.name} (${product.formattedPack}) at ${AppFormatters.formatPrice(product.price)} available? (Naurangia Bazaar)';
    final galleryImages = product.allImageUrls;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text(strings.productDetails),
        actions: [
          IconButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            icon: Text(
              strings.isHindi ? 'EN' : 'हि',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          BasketAppBarButton(strings: strings),
        ],
      ),
      floatingActionButton: const SupportChatFab(),
      body: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (galleryImages.length > 1)
                        SizedBox(
                          height: 200,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: galleryImages.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 10),
                            itemBuilder: (context, i) => InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => showBazaarImagePreviewDialog(
                                context,
                                imageUrl: galleryImages[i],
                                title: product.localizedName(strings.languageCode),
                              ),
                              child: BazaarImage(
                                imageUrl: galleryImages[i],
                                width: 220,
                                height: 200,
                                borderRadius: 14,
                                fallbackIcon: Icons.shopping_bag_outlined,
                              ),
                            ),
                          ),
                        )
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: product.imageUrl.trim().isEmpty
                                  ? null
                                  : () => showBazaarImagePreviewDialog(
                                        context,
                                        imageUrl: product.imageUrl,
                                        title:
                                            '${product.brand} ${product.localizedName(strings.languageCode)}',
                                        subtitle: product.formattedPack,
                                      ),
                              child: BazaarImage(
                                imageUrl: product.imageUrl,
                                width: 104,
                                height: 104,
                                borderRadius: 14,
                                fallbackIcon: Icons.shopping_bag_outlined,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _ProductHeaderInfo(
                                product: product,
                                strings: strings,
                              ),
                            ),
                          ],
                        ),
                      if (galleryImages.length > 1) ...[
                        const SizedBox(height: 14),
                        _ProductHeaderInfo(product: product, strings: strings),
                      ],
                      if (product.description.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(product.description),
                      ],
                      if (ref.watch(enableOrdersProvider)) ...[
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            BasketActionButton(
                              product: product,
                              shop: shop,
                              strings: strings,
                            ),
                            if (ref
                                .watch(basketByProductIdProvider)
                                .containsKey(product.productId))
                              TextButton.icon(
                                onPressed: () => context.go('/cart'),
                                icon: const Icon(
                                  Icons.shopping_cart_outlined,
                                  size: 18,
                                ),
                                label: Text(strings.viewBasket),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.storefront_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${shop.localizedName(strings.languageCode)} • ${shop.areaName} (${shop.address})',
                                style: const TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => ContactLauncher.callPhone(shop.phone),
                            icon: const Icon(Icons.call_rounded),
                            label: Text('${strings.callShop}: ${shop.phone}'),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.whatsapp,
                            ),
                            onPressed: () => ContactLauncher.openWhatsApp(
                              waNumber,
                              message: inquiryMessage,
                            ),
                            icon: const Icon(Icons.chat_rounded),
                            label: Text(strings.whatsappShop),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                context.push('/shops/${shop.shopId}'),
                            icon: const Icon(Icons.storefront_outlined),
                            label: Text(strings.shopDetails),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (comparisonGroup != null &&
                  comparisonGroup.entries.length > 1) ...[
                const SizedBox(height: 18),
                Text(
                  '${strings.compareAcrossShops} (${comparisonGroup.shopCount})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...comparisonGroup.entries.map((entry) {
                  final isCurrent = entry.product.productId == product.productId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        onTap: isCurrent
                            ? null
                            : () => context
                                .push('/products/${entry.product.productId}'),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${entry.shop.localizedName(strings.languageCode)} (${entry.shop.areaName})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (entry.isLowestPrice)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  strings.lowestPrice,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.inStock,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          '${strings.stockLabel(entry.product.stockStatus)} • ${AppFormatters.formatRelativeTime(entry.product.updatedAt, languageCode: strings.languageCode)}',
                        ),
                        trailing: Text(
                          AppFormatters.formatPrice(entry.product.price),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: entry.isLowestPrice
                                    ? AppColors.inStock
                                    : AppColors.primary,
                              ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductHeaderInfo extends StatelessWidget {
  const _ProductHeaderInfo({required this.product, required this.strings});

  final Product product;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.brand,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: AppColors.textSecondary),
        ),
        Text(
          product.localizedName(strings.languageCode),
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${AppFormatters.formatPrice(product.price)} / ${product.formattedPack}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
            ),
            if (product.hasDiscount) ...[
              Text(
                AppFormatters.formatPrice(product.effectiveMrp),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  decoration: TextDecoration.lineThrough,
                  fontSize: 14,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${product.discountPercent}% ${strings.offLabel}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StockBadge(status: product.stockStatus, strings: strings),
            Text(
              '${strings.lastUpdated}: ${AppFormatters.formatRelativeTime(product.updatedAt, languageCode: strings.languageCode)}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}
