import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';

final _orderByIdProvider = StreamProvider.family<BazaarOrder?, String>((ref, id) {
  return ref.watch(orderRepositoryProvider).watchOrderById(id);
});

class CustomerOrderDetailScreen extends ConsumerStatefulWidget {
  const CustomerOrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<CustomerOrderDetailScreen> createState() =>
      _CustomerOrderDetailScreenState();
}

class _CustomerOrderDetailScreenState
    extends ConsumerState<CustomerOrderDetailScreen> {
  Future<void> _openReviewDialog(
    BuildContext context,
    BazaarOrder order,
    Shop? shop,
    AppUser customer,
  ) async {
    int rating = 5;
    final commentCtrl = TextEditingController();
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Rate ${order.shopName}'),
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
                const SizedBox(height: 8),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Share your experience (Optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() => submitting = true);
                      try {
                        await ref.read(reviewRepositoryProvider).submitReview(
                              customer: customer,
                              shop: shop ??
                                  Shop(
                                    shopId: order.shopId,
                                    name: order.shopName,
                                    ownerName: '',
                                    phone: '',
                                    whatsapp: '',
                                    address: '',
                                    isOpen: true,
                                    isApproved: true,
                                    isActive: true,
                                  ),
                              orderId: order.orderId,
                              rating: rating,
                              comment: commentCtrl.text.trim(),
                            );
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Thank you! Your review is live.'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Failed: $e')),
                          );
                        }
                      } finally {
                        if (ctx.mounted) setDialogState(() => submitting = false);
                      }
                    },
              child: const Text('Submit Review'),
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
    final orderAsync = ref.watch(_orderByIdProvider(widget.orderId));
    final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];
    final profile = ref.watch(currentUserProfileProvider).value;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/account'),
        ),
        title: Text(strings.trackOrder),
      ),
      body: orderAsync.when(
        loading: () => AppLoadingState(message: strings.loading),
        error: (e, _) => AppErrorState(message: '$e'),
        data: (order) {
          if (order == null) {
            return AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Order not found',
              action: FilledButton(
                onPressed: () => context.go('/account'),
                child: Text(strings.myOrders),
              ),
            );
          }
          final shop =
              shops.where((s) => s.shopId == order.shopId).firstOrNull;
          const pipeline = [
            OrderStatus.placed,
            OrderStatus.confirmed,
            OrderStatus.packing,
            OrderStatus.outForDelivery,
            OrderStatus.delivered,
          ];
          final currentStageIdx = pipeline.indexOf(order.status);

          return Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  order.shopName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              Text(
                                AppFormatters.formatPrice(order.totalAmount),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Order #${order.orderId} • ETA ~${order.estimatedDeliveryMinutes} mins',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 16),
                          if (order.status == OrderStatus.cancelled)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.redSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.cancel_rounded, color: AppColors.red),
                                  SizedBox(width: 8),
                                  Text(
                                    'This order was cancelled.',
                                    style: TextStyle(
                                      color: AppColors.red,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Column(
                              children: List.generate(pipeline.length, (i) {
                                final stage = pipeline[i];
                                final reached = currentStageIdx >= i;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 13,
                                        backgroundColor: reached
                                            ? AppColors.secondary
                                            : AppColors.surfaceMuted,
                                        child: Icon(
                                          reached
                                              ? Icons.check_rounded
                                              : Icons.circle,
                                          size: reached ? 15 : 8,
                                          color: reached
                                              ? Colors.white
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        strings.orderStatusLabel(stage),
                                        style: TextStyle(
                                          fontWeight: reached
                                              ? FontWeight.w800
                                              : FontWeight.w500,
                                          color: reached
                                              ? AppColors.textPrimary
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Items (${order.totalItemCount})',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          for (final item in order.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${item.quantity} × ${item.brand} ${item.productName} (${item.unitLabel})',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatPrice(item.lineTotal),
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Delivery Area'),
                              Text(
                                order.deliveryAreaName,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Address'),
                              Flexible(
                                child: Text(
                                  order.deliveryAddress,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Payment'),
                              Text(
                                '${order.paymentMethod.value.toUpperCase()} (${order.paymentStatus.value})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          if (order.upiTransactionRef.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('UPI Ref'),
                                Text(order.upiTransactionRef),
                              ],
                            ),
                          ],
                          if (order.paymentMethod == PaymentMethod.upi &&
                              order.paymentStatus == PaymentStatus.pending &&
                              order.upiTransactionRef.isEmpty &&
                              ref.watch(appUpiConfigProvider).isConfigured) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => ContactLauncher.launchUpiPayment(
                                  upiId: ref.read(appUpiConfigProvider).upiId,
                                  payeeName:
                                      ref.read(appUpiConfigProvider).upiName,
                                  amount: order.totalAmount,
                                  orderId: order.orderId,
                                ),
                                icon: const Icon(Icons.qr_code_2_rounded),
                                label: Text(
                                  'Pay ${AppFormatters.formatPrice(order.totalAmount)} via UPI App',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (shop != null && shop.phone.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () =>
                              ContactLauncher.callPhone(shop.phone),
                          icon: const Icon(Icons.call_rounded),
                          label: Text('${strings.callShop} Shop'),
                        ),
                      if (shop != null &&
                          (shop.whatsapp.isNotEmpty || shop.phone.isNotEmpty))
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.whatsapp,
                          ),
                          onPressed: () => ContactLauncher.openWhatsApp(
                            shop.whatsapp.isNotEmpty
                                ? shop.whatsapp
                                : shop.phone,
                            message:
                                'Namaste ${shop.name}, checking my Naurangia Bazaar Order #${order.orderId}.',
                          ),
                          icon: const Icon(Icons.chat_rounded),
                          label: const Text('WhatsApp Shop'),
                        ),
                      if (profile != null)
                        FilledButton.icon(
                          onPressed: () =>
                              _openReviewDialog(context, order, shop, profile),
                          icon: const Icon(Icons.star_rounded),
                          label: const Text('Rate Shop'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
