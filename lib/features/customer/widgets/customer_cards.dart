import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';

/// Compact grid product card matching Naurangia Bazaar mobile storefront mockup.
class CustomerGridProductCard extends StatelessWidget {
  const CustomerGridProductCard({
    super.key,
    required this.product,
    required this.shop,
    required this.strings,
    required this.onTap,
    this.isBestPrice = false,
  });

  final Product product;
  final Shop? shop;
  final AppStrings strings;
  final VoidCallback onTap;
  final bool isBestPrice;

  @override
  Widget build(BuildContext context) {
    final discount = product.discountPercent;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Center(
                    child: BazaarImage(
                      imageUrl: product.imageUrl,
                      width: double.infinity,
                      height: 88,
                      borderRadius: 16,
                      fallbackIcon: Icons.shopping_bag_outlined,
                    ),
                  ),
                  if (discount > 0)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: const BoxDecoration(
                          gradient: AppColors.greenGradient,
                          borderRadius: BorderRadius.all(Radius.circular(999)),
                        ),
                        child: Text(
                          '$discount% ${strings.offLabel}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (isBestPrice)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          strings.lowestPrice,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${product.brand} ${product.localizedName(strings.languageCode)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: AppColors.textPrimary,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                '${product.formattedPack} • ${shop?.localizedName(strings.languageCode) ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppFormatters.formatPrice(product.price),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (product.hasDiscount)
                          Text(
                            AppFormatters.formatPrice(product.effectiveMrp),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                      ],
                    ),
                  ),
                  BasketActionButton(
                    product: product,
                    shop: shop,
                    strings: strings,
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomerProductCard extends StatelessWidget {
  const CustomerProductCard({
    super.key,
    required this.product,
    required this.shop,
    required this.strings,
    required this.onTap,
    this.offerCount = 1,
    this.isBestPrice = false,
  });

  final Product product;
  final Shop? shop;
  final AppStrings strings;
  final VoidCallback onTap;
  final int offerCount;
  final bool isBestPrice;

  @override
  Widget build(BuildContext context) {
    final discount = product.discountPercent;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  BazaarImage(
                    imageUrl: product.imageUrl,
                    width: 72,
                    height: 72,
                    fallbackIcon: Icons.shopping_bag_outlined,
                  ),
                  if (discount > 0)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: const BoxDecoration(
                          gradient: AppColors.greenGradient,
                          borderRadius: BorderRadius.all(Radius.circular(999)),
                        ),
                        child: Text(
                          '-$discount%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '${product.brand} ${product.localizedName(strings.languageCode)}',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              AppFormatters.formatPrice(product.price),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary,
                                  ),
                            ),
                            if (product.hasDiscount)
                              Text(
                                AppFormatters.formatPrice(product.effectiveMrp),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${product.formattedPack} • ${shop?.localizedName(strings.languageCode) ?? ''}${shop != null ? " (${shop!.areaName})" : ""}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StockBadge(status: product.stockStatus, strings: strings),
                        if (isBestPrice)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 12,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  strings.lowestPrice,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (offerCount > 1)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$offerCount ${strings.storesOffering}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${strings.lastUpdated}: ${AppFormatters.formatRelativeTime(product.updatedAt, languageCode: strings.languageCode)}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.textMuted),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        BasketActionButton(
                          product: product,
                          shop: shop,
                          strings: strings,
                          compact: true,
                        ),
                      ],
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

class CustomerShopCard extends StatelessWidget {
  const CustomerShopCard({
    super.key,
    required this.shop,
    required this.strings,
    required this.onTap,
    this.productCount = 0,
    this.ratingAvg,
    this.ratingCount = 0,
  });

  final Shop shop;
  final AppStrings strings;
  final VoidCallback onTap;
  final int productCount;
  final double? ratingAvg;
  final int ratingCount;

  @override
  Widget build(BuildContext context) {
    final waTarget =
        shop.whatsapp.trim().isNotEmpty ? shop.whatsapp : shop.phone;
    final effectiveRating = ratingAvg ?? shop.ratingAvg;
    final effectiveCount = ratingCount > 0 ? ratingCount : shop.ratingCount;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Stack(
                    children: [
                      BazaarImage(
                        imageUrl: shop.imageUrl,
                        width: 56,
                        height: 56,
                        borderRadius: 14,
                        fallbackIcon: Icons.storefront_rounded,
                      ),
                      if (shop.isApproved)
                        const Positioned(
                          right: -1,
                          bottom: -1,
                          child: CircleAvatar(
                            radius: 9,
                            backgroundColor: AppColors.secondary,
                            child: Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shop.localizedName(strings.languageCode),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${shop.areaName} • ${shop.address}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (effectiveCount > 0 || effectiveRating > 0) ...[
                              const Icon(
                                Icons.star_rounded,
                                size: 14,
                                color: AppColors.orange,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${effectiveRating.toStringAsFixed(1)} ($effectiveCount)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              '$productCount items',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: shop.isOpen
                          ? AppColors.secondarySoft
                          : AppColors.redSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: shop.isOpen
                                ? AppColors.inStock
                                : AppColors.red,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          shop.isOpen ? strings.openNow : strings.closedNow,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: shop.isOpen
                                ? AppColors.inStock
                                : AppColors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      shop.openingHours,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: AppColors.textMuted),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => ContactLauncher.callPhone(shop.phone),
                    icon: const Icon(Icons.call_rounded, size: 16),
                    label: Text(strings.callShop),
                  ),
                  TextButton.icon(
                    onPressed: () => ContactLauncher.openWhatsApp(waTarget),
                    icon: const Icon(
                      Icons.chat_rounded,
                      size: 16,
                      color: AppColors.whatsapp,
                    ),
                    label: Text(
                      strings.whatsappShop,
                      style: const TextStyle(color: AppColors.whatsapp),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Standard section heading for the redesigned storefront:
/// bold title on the left, optional text action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          if (actionIcon != null)
            TextButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 16),
              label: Text(actionLabel!),
            )
          else
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
      ],
    );
  }
}
