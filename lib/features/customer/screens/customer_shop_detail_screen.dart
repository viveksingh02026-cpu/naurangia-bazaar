import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';

class CustomerShopDetailScreen extends ConsumerStatefulWidget {
  const CustomerShopDetailScreen({
    super.key,
    required this.shopId,
  });

  final String shopId;

  @override
  ConsumerState<CustomerShopDetailScreen> createState() =>
      _CustomerShopDetailScreenState();
}

class _CustomerShopDetailScreenState
    extends ConsumerState<CustomerShopDetailScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final shopsAsync = ref.watch(publicShopsProvider);
    final productsAsync = ref.watch(publicProductsProvider);

    if (shopsAsync.isLoading) {
      return Scaffold(body: AppLoadingState(message: strings.loading));
    }

    final shops = shopsAsync.value ?? const <Shop>[];
    final shop = shops.where((s) => s.shopId == widget.shopId).firstOrNull;
    if (shop == null) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.shopDetails)),
        body: AppEmptyState(
          icon: Icons.storefront_outlined,
          title: strings.noShopsFound,
          action: FilledButton(
            onPressed: () => context.go('/shops'),
            child: Text(strings.browseAllShops),
          ),
        ),
      );
    }

    final allPublicProducts = productsAsync.value ?? const <Product>[];
    final shopProducts = allPublicProducts.where((p) {
      if (p.shopId != shop.shopId || !p.isActive || p.isModeratedBlocked) {
        return false;
      }
      if (_search.isEmpty) return true;
      return '${p.name} ${p.nameHi} ${p.brand}'
          .toLowerCase()
          .contains(_search);
    }).toList();

    final waNumber =
        shop.whatsapp.trim().isNotEmpty ? shop.whatsapp : shop.phone;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/shops'),
        ),
        title: Text(shop.localizedName(strings.languageCode)),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(strings.isHindi ? 'English' : 'हिन्दी'),
          ),
          BasketAppBarButton(strings: strings),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (shop.posterUrl.trim().isNotEmpty)
                      InkWell(
                        onTap: () => showBazaarImagePreviewDialog(
                          context,
                          imageUrl: shop.posterUrl,
                          title: shop.localizedName(strings.languageCode),
                          subtitle: strings.shopPoster,
                        ),
                        child: Stack(
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 280),
                              child: SizedBox(
                                width: double.infinity,
                                child: AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: BazaarImage(
                                    imageUrl: shop.posterUrl,
                                    borderRadius: 0,
                                    fit: BoxFit.cover,
                                    fallbackIcon: Icons.panorama_outlined,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.62),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.zoom_out_map_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      strings.tapToZoom,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: shop.imageUrl.trim().isEmpty
                                    ? null
                                    : () => showBazaarImagePreviewDialog(
                                          context,
                                          imageUrl: shop.imageUrl,
                                          title: shop.localizedName(
                                              strings.languageCode),
                                        ),
                                child: BazaarImage(
                                  imageUrl: shop.imageUrl,
                                  width: 72,
                                  height: 72,
                                  fallbackIcon: Icons.storefront_rounded,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      shop.localizedName(strings.languageCode),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${strings.owner}: ${shop.ownerName}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                              color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 6),
                                    Chip(
                                      label: Text(
                                        shop.isOpen
                                            ? strings.openNow
                                            : strings.closedNow,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text('${strings.address}: ${shop.address}'),
                          if (shop.landmark.isNotEmpty)
                            Text('${strings.landmark}: ${shop.landmark}'),
                          Text('${strings.openingHours}: ${shop.openingHours}'),
                          if (shop.description.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              shop.description,
                              style:
                                  const TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    ContactLauncher.callPhone(shop.phone),
                                icon: const Icon(Icons.call_rounded),
                                label: Text('${strings.callShop}: ${shop.phone}'),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.whatsapp,
                                ),
                                onPressed: () => ContactLauncher.openWhatsApp(
                                  waNumber,
                                  message:
                                      'Namaste ${shop.name}, contacting from Naurangia Bazaar.',
                                ),
                                icon: const Icon(Icons.chat_rounded),
                                label: Text(strings.whatsappShop),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '${strings.productsInShop} (${shopProducts.length})',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: InputDecoration(
                  hintText: strings.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
                onChanged: (v) =>
                    setState(() => _search = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 12),
              if (shopProducts.isEmpty)
                AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: strings.noProductsFound,
                )
              else
                ...shopProducts.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CustomerProductCard(
                      product: p,
                      shop: shop,
                      strings: strings,
                      onTap: () => context.go('/products/${p.productId}'),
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
