import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';

final availableDeliveryOrdersProvider =
    StreamProvider.autoDispose<List<BazaarOrder>>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isDeliveryBoy) {
    return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
  }
  return ref
      .watch(orderRepositoryProvider)
      .watchAvailableDeliveryOrders(profile.assignedAreas);
});

final myDeliveriesProvider =
    StreamProvider.autoDispose<List<BazaarOrder>>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isDeliveryBoy) {
    return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
  }
  return ref.watch(orderRepositoryProvider).watchMyDeliveries(profile.uid);
});

/// 2-tab Delivery Boy Dashboard matching Naurangia Bazaar's purple-white theme.
class DeliveryDashboardScreen extends ConsumerStatefulWidget {
  const DeliveryDashboardScreen({super.key});

  @override
  ConsumerState<DeliveryDashboardScreen> createState() =>
      _DeliveryDashboardScreenState();
}

class _DeliveryDashboardScreenState
    extends ConsumerState<DeliveryDashboardScreen> {
  final Set<String> _busyOrderIds = <String>{};

  Future<void> _acceptOrder(AppUser deliveryBoy, BazaarOrder order) async {
    if (_busyOrderIds.contains(order.orderId)) return;
    setState(() => _busyOrderIds.add(order.orderId));
    try {
      await ref.read(orderRepositoryProvider).acceptDeliveryOrder(
            deliveryBoy: deliveryBoy,
            orderId: order.orderId,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.inStock,
            content: Text('Order #${order.orderId} accept ho gaya!'),
          ),
        );
    } on OrderAlreadyAssignedException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.orangeDark,
            content: Text(e.message),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.redDark,
            content: Text('Accept nahi ho saka: $e'),
          ),
        );
    } finally {
      if (mounted) setState(() => _busyOrderIds.remove(order.orderId));
    }
  }

  Future<void> _markOutForDelivery(
    AppUser deliveryBoy,
    BazaarOrder order,
  ) async {
    if (_busyOrderIds.contains(order.orderId)) return;
    setState(() => _busyOrderIds.add(order.orderId));
    try {
      await ref.read(orderRepositoryProvider).updateDeliveryOrderProgress(
            deliveryBoy: deliveryBoy,
            order: order,
            nextStatus: OrderStatus.outForDelivery,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Order #${order.orderId} Out for Delivery marked!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.redDark,
          content: Text('Update failed: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderIds.remove(order.orderId));
    }
  }

  Future<void> _confirmDelivered(
    AppUser deliveryBoy,
    BazaarOrder order,
  ) async {
    final paymentLabel =
        order.paymentMethod == PaymentMethod.upi ? 'UPI' : 'Cash';
    bool collected = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Mark Order Delivered?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Order #${order.orderId} • ${AppFormatters.formatPrice(order.totalAmount)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: collected,
                activeColor: AppColors.inStock,
                title: Text('$paymentLabel collected'),
                subtitle: Text(
                  'Customer se ${AppFormatters.formatPrice(order.totalAmount)} mil gaya?',
                ),
                onChanged: (v) => setDialogState(() => collected = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.inStock,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Mark Delivered'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    setState(() => _busyOrderIds.add(order.orderId));
    try {
      await ref.read(orderRepositoryProvider).updateDeliveryOrderProgress(
            deliveryBoy: deliveryBoy,
            order: order,
            nextStatus: OrderStatus.delivered,
            paymentCollected: collected,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.inStock,
          content: Text('Order #${order.orderId} Delivered!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.redDark,
          content: Text('Update failed: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderIds.remove(order.orderId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    if (profileAsync.isLoading) {
      return const Scaffold(body: AppLoadingState());
    }
    final profile = profileAsync.value;
    if (profile == null || !profile.isDeliveryBoy) {
      return Scaffold(
        appBar: AppBar(title: const Text('Delivery Dashboard')),
        body: AppEmptyState(
          icon: Icons.delivery_dining_rounded,
          title: 'Delivery access required',
          subtitle: 'Only assigned Delivery Boys can access this dashboard.',
          action: FilledButton(
            onPressed: () => context.go('/'),
            child: const Text('Back to Home'),
          ),
        ),
      );
    }

    final availableAsync = ref.watch(availableDeliveryOrdersProvider);
    final myAsync = ref.watch(myDeliveriesProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/');
      },
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: AppColors.canvas,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delivery Dashboard',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  profile.assignedAreas.isNotEmpty
                      ? 'Areas: ${profile.assignedAreas.join(", ")}'
                      : profile.areaName,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Customer Home',
                icon: const Icon(Icons.storefront_outlined, color: Colors.white),
                onPressed: () => context.go('/'),
              ),
              IconButton(
                tooltip: 'Sign Out',
                icon: const Icon(Icons.logout_rounded, color: Colors.white),
                onPressed: () async {
                  await ref.read(authRepositoryProvider).signOut();
                  if (context.mounted) context.go('/');
                },
              ),
            ],
            bottom: const TabBar(
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [
                Tab(
                  icon: Icon(Icons.inbox_rounded),
                  text: 'Available Orders',
                ),
                Tab(
                  icon: Icon(Icons.delivery_dining_rounded),
                  text: 'My Deliveries',
                ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              // Tab 1: Available Orders
              availableAsync.when(
                loading: () => const AppLoadingState(),
                error: (e, _) => AppErrorState(
                  message: 'Could not load orders: $e',
                  onRetry: () =>
                      ref.invalidate(availableDeliveryOrdersProvider),
                ),
                data: (orders) {
                  if (orders.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.check_circle_outline_rounded,
                      title: 'Abhi koi naya order available nahi hai',
                      subtitle:
                          'Aapke assigned areas mein naya order aate hi yahan dikhega.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(availableDeliveryOrdersProvider),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final order = orders[idx];
                        final busy = _busyOrderIds.contains(order.orderId);
                        return _AvailableOrderCard(
                          order: order,
                          busy: busy,
                          onAccept: () => _acceptOrder(profile, order),
                        );
                      },
                    ),
                  );
                },
              ),

              // Tab 2: My Deliveries
              myAsync.when(
                loading: () => const AppLoadingState(),
                error: (e, _) => AppErrorState(
                  message: 'Could not load deliveries: $e',
                  onRetry: () => ref.invalidate(myDeliveriesProvider),
                ),
                data: (orders) {
                  if (orders.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.delivery_dining_outlined,
                      title: 'Koi assigned delivery nahi hai',
                      subtitle:
                          '"Available Orders" tab se order accept karein.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(myDeliveriesProvider),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final order = orders[idx];
                        final busy = _busyOrderIds.contains(order.orderId);
                        return _MyDeliveryCard(
                          order: order,
                          busy: busy,
                          onOutForDelivery: () =>
                              _markOutForDelivery(profile, order),
                          onMarkDelivered: () =>
                              _confirmDelivered(profile, order),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvailableOrderCard extends StatelessWidget {
  const _AvailableOrderCard({
    required this.order,
    required this.busy,
    required this.onAccept,
  });

  final BazaarOrder order;
  final bool busy;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final landmark = order.landmark.trim().isNotEmpty
        ? order.landmark.trim()
        : order.deliveryAddress.trim();
    final payLabel =
        order.paymentMethod == PaymentMethod.upi ? 'UPI' : 'COD';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primarySoft,
                  child: Icon(
                    Icons.storefront_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${order.deliveryAreaName} • ${order.totalItemCount} items',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  AppFormatters.formatPrice(order.totalAmount),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 16.5,
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            if (landmark.isNotEmpty)
              _InfoLine(icon: Icons.location_on_outlined, text: landmark),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _BadgeChip(
                  label: payLabel,
                  color: order.paymentMethod == PaymentMethod.upi
                      ? AppColors.blue
                      : AppColors.orangeDark,
                  bg: order.paymentMethod == PaymentMethod.upi
                      ? AppColors.blueSoft
                      : AppColors.orangeSoft,
                ),
                if (order.deliverySlot.trim().isNotEmpty)
                  _BadgeChip(
                    label: order.deliverySlot.trim(),
                    color: AppColors.primaryDark,
                    bg: AppColors.primarySoft,
                  ),
                _BadgeChip(
                  label: order.status.value.toUpperCase(),
                  color: AppColors.secondaryDark,
                  bg: AppColors.secondarySoft,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: busy ? null : onAccept,
                icon: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 19),
                label: Text(
                  busy ? 'Accepting...' : 'Accept Order',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyDeliveryCard extends StatelessWidget {
  const _MyDeliveryCard({
    required this.order,
    required this.busy,
    required this.onOutForDelivery,
    required this.onMarkDelivered,
  });

  final BazaarOrder order;
  final bool busy;
  final VoidCallback onOutForDelivery;
  final VoidCallback onMarkDelivered;

  @override
  Widget build(BuildContext context) {
    final landmark = order.landmark.trim().isNotEmpty
        ? order.landmark.trim()
        : order.deliveryAddress.trim();
    final isDelivered = order.status == OrderStatus.delivered;
    final isCancelled = order.status == OrderStatus.cancelled;
    final isOut = order.status == OrderStatus.outForDelivery;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${order.shopName} → ${order.customerName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      Text(
                        '#${order.orderId} • ${order.totalItemCount} items • ${AppFormatters.formatPrice(order.totalAmount)}',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                _BadgeChip(
                  label: order.status.value.replaceAll('_', ' ').toUpperCase(),
                  color: isDelivered
                      ? AppColors.inStock
                      : (isCancelled ? AppColors.red : AppColors.primary),
                  bg: isDelivered
                      ? AppColors.secondarySoft
                      : (isCancelled
                          ? AppColors.redSoft
                          : AppColors.primarySoft),
                ),
              ],
            ),
            const Divider(height: 16),
            _InfoLine(
              icon: Icons.location_on_outlined,
              text: '${order.deliveryAreaName} • $landmark',
            ),
            if (order.deliverySlot.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              _InfoLine(
                icon: Icons.schedule_rounded,
                text: order.deliverySlot.trim(),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: order.customerPhone.trim().isEmpty
                      ? null
                      : () => ContactLauncher.callPhone(order.customerPhone),
                  icon: const Icon(Icons.call_rounded, size: 17),
                  label: const Text('Call Customer'),
                ),
                const SizedBox(width: 8),
                if (!isDelivered && !isCancelled)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isOut ? AppColors.inStock : AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: busy
                          ? null
                          : (isOut ? onMarkDelivered : onOutForDelivery),
                      icon: Icon(
                        isOut
                            ? Icons.task_alt_rounded
                            : Icons.delivery_dining_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isOut ? 'Mark Delivered' : 'Out for Delivery',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.8,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.color,
    required this.bg,
  });

  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
