import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';

class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(shoppingListProvider);
    final config = ref.watch(appDeliveryConfigProvider);
    final subtotal = ref.watch(shoppingListSubtotalProvider);
    final remaining = ref.watch(shoppingListRemainingProvider);
    final isReady = ref.watch(isMinOrderMetProvider);
    final grandTotal = ref.watch(shoppingListGrandTotalProvider);
    final liveProducts =
        ref.watch(publicProductsProvider).value ?? const <Product>[];
    final productsById = {for (final p in liveProducts) p.productId: p};
    final notifier = ref.read(shoppingListProvider.notifier);

    final body = items.isEmpty
        ? AppEmptyState(
            icon: Icons.shopping_cart_outlined,
            title: 'Aapki Shopping List khali hai',
            subtitle:
                'Home Delivery items ko "+ Add" dabakar apni list mein jodein.',
            action: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => context.go('/'),
              icon: const Icon(Icons.storefront_rounded, size: 18),
              label: const Text(
                'Browse Products',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          )
        : Column(
            children: [
              // Top Progress Banner
              _MinOrderProgressBanner(
                subtotal: subtotal,
                minOrderAmount: config.minOrderAmount,
                remaining: remaining,
                isReady: isReady,
              ),

              // Items List
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppBreakpoints.maxContentWidth,
                    ),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final live = productsById[item.productId];
                        final unitPrice = live?.price ?? item.unitPrice;
                        final lineTotal = unitPrice * item.quantity;
                        final imageUrl =
                            (live?.imageUrl.trim().isNotEmpty ?? false)
                                ? live!.imageUrl
                                : item.imageUrl;

                        return _ShoppingListRowCard(
                          item: item,
                          unitPrice: unitPrice,
                          lineTotal: lineTotal,
                          imageUrl: imageUrl,
                          onTap: () =>
                              context.push('/products/${item.productId}'),
                          onIncrement: () => notifier.increment(item.productId),
                          onDecrement: () => notifier.decrement(item.productId),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // Bottom Sticky Summary Bar
              _ShoppingListStickyFooter(
                subtotal: subtotal,
                deliveryFee: config.deliveryFee,
                grandTotal: grandTotal,
                minOrderAmount: config.minOrderAmount,
                isReady: isReady,
                onOrderNow: isReady ? () => context.push('/checkout') : null,
              ),
            ],
          );

    if (embeddedInShell) {
      return body;
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/'),
        ),
        title: const Text('Shopping List'),
        actions: [
          if (items.isNotEmpty)
            TextButton.icon(
              onPressed: () => _confirmClear(context, ref, items.length),
              icon: const Icon(
                Icons.delete_sweep_outlined,
                size: 18,
                color: AppColors.red,
              ),
              label: const Text(
                'Clear',
                style: TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: body,
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    WidgetRef ref,
    int count,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Shopping List'),
        content: Text('Remove all $count items from your Shopping List?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(shoppingListProvider.notifier).clear();
    }
  }
}

class _MinOrderProgressBanner extends StatelessWidget {
  const _MinOrderProgressBanner({
    required this.subtotal,
    required this.minOrderAmount,
    required this.remaining,
    required this.isReady,
  });

  final double subtotal;
  final double minOrderAmount;
  final double remaining;
  final bool isReady;

  @override
  Widget build(BuildContext context) {
    final progress = minOrderAmount <= 0
        ? 1.0
        : (subtotal / minOrderAmount).clamp(0.0, 1.0);
    final bgColor = isReady ? AppColors.secondarySoft : AppColors.orangeSoft;
    final fgColor = isReady ? AppColors.inStock : AppColors.orangeDark;
    final message = isReady
        ? 'Badhai ho! Aapka order ready hai'
        : 'Order ke liye ${AppFormatters.formatPrice(remaining)} ka saman aur jodein';

    return Container(
      width: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isReady
                    ? Icons.check_circle_rounded
                    : Icons.local_shipping_outlined,
                color: fgColor,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: fgColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.75),
              valueColor: AlwaysStoppedAnimation<Color>(fgColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShoppingListRowCard extends StatelessWidget {
  const _ShoppingListRowCard({
    required this.item,
    required this.unitPrice,
    required this.lineTotal,
    required this.imageUrl,
    required this.onTap,
    required this.onIncrement,
    required this.onDecrement,
  });

  final ShoppingListItem item;
  final double unitPrice;
  final double lineTotal;
  final String imageUrl;
  final VoidCallback onTap;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BazaarImage(
                imageUrl: imageUrl,
                width: 60,
                height: 60,
                borderRadius: 12,
                fallbackIcon: Icons.shopping_bag_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppColors.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.unitLabel} • ${AppFormatters.formatPrice(unitPrice)} each',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppFormatters.formatPrice(lineTotal),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                      tooltip: item.quantity <= 1 ? 'Remove' : 'Decrease',
                      onPressed: onDecrement,
                      icon: Icon(
                        item.quantity <= 1
                            ? Icons.delete_outline_rounded
                            : Icons.remove_rounded,
                        size: 18,
                        color: item.quantity <= 1
                            ? AppColors.red
                            : AppColors.primary,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${item.quantity}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                      tooltip: 'Increase',
                      onPressed: onIncrement,
                      icon: const Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: AppColors.primary,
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

class _ShoppingListStickyFooter extends StatelessWidget {
  const _ShoppingListStickyFooter({
    required this.subtotal,
    required this.deliveryFee,
    required this.grandTotal,
    required this.minOrderAmount,
    required this.isReady,
    required this.onOrderNow,
  });

  final double subtotal;
  final double deliveryFee;
  final double grandTotal;
  final double minOrderAmount;
  final bool isReady;
  final VoidCallback? onOrderNow;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x141C1917),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 14 + bottomInset),
      child: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Subtotal',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  Text(
                    AppFormatters.formatPrice(subtotal),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Delivery Fee',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  Text(
                    AppFormatters.formatPrice(deliveryFee),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Grand Total',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    AppFormatters.formatPrice(grandTotal),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isReady ? AppColors.secondaryDark : Colors.grey.shade400,
                    disabledBackgroundColor: Colors.grey.shade300,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.grey.shade700,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: onOrderNow,
                  child: Text(
                    isReady
                        ? 'Order Now • ${AppFormatters.formatPrice(grandTotal)}'
                        : 'Min. Order ${AppFormatters.formatPrice(minOrderAmount)} zaroori hai',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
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
