import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';

/// Top AppBar Shopping List icon with live red/purple item count badge.
class ShoppingListAppBarButton extends ConsumerWidget {
  const ShoppingListAppBarButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemCount = ref.watch(shoppingListTotalUnitsProvider);
    return IconButton(
      tooltip: 'Shopping List',
      constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      onPressed: onPressed ?? () => context.push('/shopping-list'),
      icon: Badge.count(
        count: itemCount,
        isLabelVisible: itemCount > 0,
        backgroundColor: AppColors.primary,
        textStyle: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        child: const Icon(
          Icons.shopping_cart_outlined,
          color: AppColors.textPrimary,
          size: 24,
        ),
      ),
    );
  }
}

/// Reusable purple `+ Add` button that transforms into a `- 1 +` stepper
/// once the product is added to the local Shopping List.
class ShoppingListActionButton extends ConsumerWidget {
  const ShoppingListActionButton({
    super.key,
    required this.product,
    required this.shop,
    this.compact = true,
    this.fullWidth = false,
    this.label = '+ Add to Shopping List',
  });

  final Product product;
  final Shop? shop;
  final bool compact;
  final bool fullWidth;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byId = ref.watch(shoppingListByProductIdProvider);
    final existing = byId[product.productId];
    final outOfStock = product.stockStatus == StockStatus.outOfStock;
    final notifier = ref.read(shoppingListProvider.notifier);

    if (existing != null) {
      final height = compact ? 30.0 : 46.0;
      final iconSize = compact ? 15.0 : 20.0;
      final btnMin = compact ? 26.0 : 42.0;

      return Container(
        height: height,
        width: fullWidth ? double.infinity : null,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(compact ? 10 : 14),
        ),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(compact ? 10 : 14),
              onTap: () => notifier.decrement(product.productId),
              child: SizedBox(
                width: btnMin,
                height: height,
                child: Icon(
                  existing.quantity <= 1
                      ? Icons.delete_outline_rounded
                      : Icons.remove_rounded,
                  size: iconSize,
                  color: Colors.white,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 12),
              child: Text(
                '${existing.quantity}',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: compact ? 12 : 16,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(compact ? 10 : 14),
              onTap: () => notifier.increment(product.productId),
              child: SizedBox(
                width: btnMin,
                height: height,
                child: Icon(
                  Icons.add_rounded,
                  size: iconSize,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: compact ? 30 : 46,
      width: fullWidth ? double.infinity : null,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor:
              outOfStock ? AppColors.textSecondary : AppColors.primary,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 18,
          ),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 10 : 14),
          ),
        ),
        onPressed: outOfStock
            ? null
            : () {
                notifier.addProduct(product, shop);
              },
        child: Text(
          outOfStock ? 'Out' : (compact ? '+ Add' : label),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compact ? 11.5 : 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Slim floating summary bar pinned above the bottom navigation bar whenever
/// the Shopping List contains at least 1 item.
class ShoppingListFloatingBar extends ConsumerWidget {
  const ShoppingListFloatingBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalUnits = ref.watch(shoppingListTotalUnitsProvider);
    if (totalUnits <= 0) return const SizedBox.shrink();

    final subtotal = ref.watch(shoppingListSubtotalProvider);
    final remaining = ref.watch(shoppingListRemainingProvider);
    final isReady = ref.watch(isMinOrderMetProvider);

    final statusColor = isReady ? AppColors.secondaryDark : AppColors.orangeDark;
    final barColor = isReady ? const Color(0xFF15803D) : AppColors.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: barColor,
        elevation: 6,
        shadowColor: barColor.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/shopping-list'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.shopping_basket_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$totalUnits ${totalUnits == 1 ? 'Item' : 'Items'} • ${AppFormatters.formatPrice(subtotal)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        isReady
                            ? 'Order ready!'
                            : 'Order ke liye ${AppFormatters.formatPrice(remaining)} aur jodein',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isReady
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFEF3C7),
                          fontSize: 11.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'List Dekhein →',
                    style: TextStyle(
                      color: isReady ? statusColor : AppColors.primary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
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
