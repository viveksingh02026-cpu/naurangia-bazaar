import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';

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

  Future<void> _openWriteReviewDialog(
    BuildContext context,
    Shop shop,
    AppUser customer,
  ) async {
    int rating = 5;
    final commentCtrl = TextEditingController();
    bool busy = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Review ${shop.name}'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final star = i + 1;
                    return IconButton(
                      onPressed: () => setDialogState(() => rating = star),
                      icon: Icon(
                        star <= rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: AppColors.orange,
                        size: 32,
                      ),
                    );
                  }),
                ),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Your review (Optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() => busy = true);
                      try {
                        await ref.read(reviewRepositoryProvider).submitReview(
                              customer: customer,
                              shop: shop,
                              rating: rating,
                              comment: commentCtrl.text.trim(),
                            );
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Review posted!')),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      } finally {
                        if (ctx.mounted) setDialogState(() => busy = false);
                      }
                    },
              child: const Text('Post Review'),
            ),
          ],
        ),
      ),
    );
    commentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final shopsAsync = ref.watch(publicShopsProvider);
    final productsAsync = ref.watch(publicProductsProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final allReviews =
        ref.watch(publicReviewsProvider).value ?? const <Review>[];
    final shopReviews =
        allReviews.where((r) => r.shopId == widget.shopId).toList();
    final ratingsByShop = ref.watch(shopRatingsByShopIdProvider);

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
      if (p.shopId != shop.shopId || !p.isPubliclyVisible) {
        return false;
      }
      if (_search.isEmpty) return true;
      return '${p.name} ${p.nameHi} ${p.brand}'
          .toLowerCase()
          .contains(_search);
    }).toList();

    final waNumber =
        shop.whatsapp.trim().isNotEmpty ? shop.whatsapp : shop.phone;
    final ratingStats = ratingsByShop[shop.shopId];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/shops'),
        ),
        title: Text(shop.localizedName(strings.languageCode)),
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
                                borderRadius: BorderRadius.circular(14),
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
                                  borderRadius: 14,
                                  fallbackIcon: Icons.storefront_rounded,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            shop.localizedName(
                                              strings.languageCode,
                                            ),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ),
                                        if (shop.isApproved)
                                          const Icon(
                                            Icons.verified_rounded,
                                            color: AppColors.secondary,
                                            size: 20,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${strings.owner}: ${shop.ownerName} • 📍 ${shop.areaName}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                              color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        Chip(
                                          backgroundColor: shop.isOpen
                                              ? AppColors.secondarySoft
                                              : AppColors.redSoft,
                                          label: Text(
                                            shop.isOpen
                                                ? strings.openNow
                                                : strings.closedNow,
                                            style: TextStyle(
                                              color: shop.isOpen
                                                  ? AppColors.inStock
                                                  : AppColors.red,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (ratingStats != null)
                                          Chip(
                                            avatar: const Icon(
                                              Icons.star_rounded,
                                              size: 16,
                                              color: AppColors.orange,
                                            ),
                                            label: Text(
                                              '${ratingStats.avg.toStringAsFixed(1)} (${ratingStats.count})',
                                            ),
                                          ),
                                      ],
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
                      onTap: () => context.push('/products/${p.productId}'),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              FeatureGate(
                featureKey: 'customer.reviews',
                areaId: shop.areaId,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Customer Reviews (${shopReviews.length})',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (profile != null)
                          TextButton.icon(
                            onPressed: () =>
                                _openWriteReviewDialog(context, shop, profile),
                            icon: const Icon(Icons.rate_review_outlined, size: 17),
                            label: const Text('Write Review'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (shopReviews.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(14),
                          child: Text('No reviews for this shop yet.'),
                        ),
                      )
                    else
                      for (final rev in shopReviews)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        rev.customerName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: List.generate(
                                        5,
                                        (i) => Icon(
                                          i < rev.rating
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 16,
                                          color: AppColors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (rev.comment.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(rev.comment),
                                ],
                                if (rev.sellerReply.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Shop Reply: ${rev.sellerReply}',
                                      style: const TextStyle(
                                        color: AppColors.primaryDark,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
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
  }
}
