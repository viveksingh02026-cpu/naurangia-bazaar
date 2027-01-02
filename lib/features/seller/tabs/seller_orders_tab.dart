import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerOrdersTab extends ConsumerStatefulWidget {
  const SellerOrdersTab({
    super.key,
    required this.sellerUid,
    required this.shopId,
  });

  final String sellerUid;
  final String shopId;

  @override
  ConsumerState<SellerOrdersTab> createState() => _SellerOrdersTabState();
}

class _SellerOrdersTabState extends ConsumerState<SellerOrdersTab> {
  OrderStatus? _statusFilter;

  OrderStatus? _nextStage(OrderStatus current) {
    switch (current) {
      case OrderStatus.pending:
      case OrderStatus.placed:
        return OrderStatus.confirmed;
      case OrderStatus.confirmed:
        return OrderStatus.packing;
      case OrderStatus.assigned:
        return OrderStatus.outForDelivery;
      case OrderStatus.packing:
        return OrderStatus.outForDelivery;
      case OrderStatus.outForDelivery:
        return OrderStatus.delivered;
      case OrderStatus.delivered:
      case OrderStatus.cancelled:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final ordersAsync = ref.watch(sellerOrdersProvider(widget.shopId));

    return FeatureGate(
      featureKey: 'seller.orders',
      shopId: widget.shopId,
      showDisabledNotice: true,
      child: ordersAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: 'Failed to load orders: $e',
        onRetry: () => ref.invalidate(sellerOrdersProvider(widget.shopId)),
      ),
      data: (orders) {
        final filtered = _statusFilter == null
            ? orders
            : orders.where((o) => o.status == _statusFilter).toList();

        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('All (${orders.length})'),
                      selected: _statusFilter == null,
                      onSelected: (_) => setState(() => _statusFilter = null),
                    ),
                  ),
                  for (final s in OrderStatus.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          '${strings.orderStatusLabel(s)} (${orders.where((o) => o.status == s).length})',
                        ),
                        selected: _statusFilter == s,
                        onSelected: (_) => setState(() => _statusFilter = s),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? AppEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: strings.isHindi
                          ? 'अभी कोई ऑर्डर नहीं है'
                          : 'No orders in this filter',
                      subtitle: strings.isHindi
                          ? 'ग्राहक द्वारा ऑर्डर करने पर यहाँ तुरंत दिखाई देगा।'
                          : 'Customer orders placed for your shop appear here in real time.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final order = filtered[idx];
                        final nextStage = _nextStage(order.status);
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${order.customerName} (${order.deliveryAreaName})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      AppFormatters.formatPrice(order.totalAmount),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primary,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${strings.orderStatusLabel(order.status)} • ${order.paymentMethod.value.toUpperCase()} (${order.paymentStatus.value}) • ${AppFormatters.formatRelativeTime(order.createdAt, languageCode: strings.languageCode)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.textSecondary),
                                ),
                                const SizedBox(height: 8),
                                for (final item in order.items)
                                  Text(
                                    '• ${item.quantity} × ${item.brand} ${item.productName} (${item.unitLabel}) — ${AppFormatters.formatPrice(item.lineTotal)}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                const SizedBox(height: 6),
                                Text(
                                  'Address: ${order.deliveryAddress}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if (order.upiTransactionRef.isNotEmpty)
                                  Text(
                                    'UPI Ref: ${order.upiTransactionRef}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (nextStage != null)
                                      FilledButton.icon(
                                        onPressed: () => ref
                                            .read(orderRepositoryProvider)
                                            .updateOrderStatus(
                                              actorUid: widget.sellerUid,
                                              actorRole: UserRole.seller,
                                              order: order,
                                              nextStatus: nextStage,
                                            ),
                                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                                        label: Text(
                                          'Mark ${strings.orderStatusLabel(nextStage)}',
                                        ),
                                      ),
                                    if (order.paymentMethod == PaymentMethod.upi &&
                                        order.paymentStatus !=
                                            PaymentStatus.verified &&
                                        order.paymentStatus != PaymentStatus.paid)
                                      OutlinedButton.icon(
                                        onPressed: () => ref
                                            .read(orderRepositoryProvider)
                                            .updatePaymentStatus(
                                              actorUid: widget.sellerUid,
                                              actorRole: UserRole.seller,
                                              order: order,
                                              nextPaymentStatus:
                                                  PaymentStatus.verified,
                                            ),
                                        icon: const Icon(Icons.verified_outlined, size: 16),
                                        label: const Text('Verify UPI Payment'),
                                      ),
                                    if (order.customerPhone.isNotEmpty)
                                      OutlinedButton.icon(
                                        onPressed: () => ContactLauncher.callPhone(
                                          order.customerPhone,
                                        ),
                                        icon: const Icon(Icons.call_rounded, size: 16),
                                        label: Text(strings.callShop),
                                      ),
                                    if (order.status != OrderStatus.delivered &&
                                        order.status != OrderStatus.cancelled)
                                      TextButton(
                                        onPressed: () => ref
                                            .read(orderRepositoryProvider)
                                            .updateOrderStatus(
                                              actorUid: widget.sellerUid,
                                              actorRole: UserRole.seller,
                                              order: order,
                                              nextStatus: OrderStatus.cancelled,
                                              note: 'Cancelled by seller',
                                            ),
                                        child: const Text(
                                          'Cancel',
                                          style: TextStyle(color: AppColors.red),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
      ),
    );
  }
}
