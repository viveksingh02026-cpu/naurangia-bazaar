import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminOrdersTab extends ConsumerStatefulWidget {
  const AdminOrdersTab({super.key});

  @override
  ConsumerState<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends ConsumerState<AdminOrdersTab> {
  OrderStatus? _statusFilter;
  String _search = '';

  List<AppUser> _deliveryBoysForOrder(
    List<AppUser> allUsers,
    BazaarOrder order,
  ) {
    final boys = allUsers
        .where((u) =>
            u.role == UserRole.deliveryBoy && u.adminStatus != 'suspended')
        .toList();
    final areaId = order.deliveryAreaId.trim().toLowerCase();
    boys.sort((a, b) {
      final aMatch = a.assignedAreas
              .any((id) => id.trim().toLowerCase() == areaId)
          ? 0
          : 1;
      final bMatch = b.assignedAreas
              .any((id) => id.trim().toLowerCase() == areaId)
          ? 0
          : 1;
      if (aMatch != bMatch) return aMatch.compareTo(bMatch);
      return a.displayName.compareTo(b.displayName);
    });
    return boys;
  }

  Future<void> _assignDeliveryBoy({
    required AppUser actor,
    required BazaarOrder order,
    required AppUser boy,
  }) async {
    try {
      await ref.read(orderRepositoryProvider).assignDeliveryBoyByAdmin(
            actor: actor,
            order: order,
            deliveryBoy: boy,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order #${order.orderId} assigned to ${boy.displayName}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.redDark,
          content: Text('Assignment failed: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(currentUserProfileProvider).value;
    final adminUid = actor?.uid ?? '';
    final actorRole = actor?.role ?? UserRole.admin;
    final ordersAsync = ref.watch(adminOrdersProvider);
    final users = ref.watch(adminUsersProvider).value ?? const <AppUser>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Orders Management',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search customer, shop, or area...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) =>
                          setState(() => _search = v.trim().toLowerCase()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _statusFilter == null,
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                    ),
                    for (final s in OrderStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s.value.replaceAll('_', ' ').toUpperCase()),
                          selected: _statusFilter == s,
                          onSelected: (_) => setState(() => _statusFilter = s),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ordersAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (orders) {
              final filtered = orders.where((o) {
                if (_statusFilter != null && o.status != _statusFilter) {
                  return false;
                }
                if (_search.isEmpty) return true;
                return '${o.orderId} ${o.customerName} ${o.customerPhone} ${o.shopName} ${o.deliveryAreaName} ${o.upiTransactionRef} ${o.deliveryBoyName ?? ''}'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No orders match filter',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final o = filtered[idx];
                  final canAssignBoy = o.status == OrderStatus.pending ||
                      o.status == OrderStatus.placed ||
                      o.status == OrderStatus.confirmed ||
                      o.status == OrderStatus.assigned;
                  final candidateBoys = _deliveryBoysForOrder(users, o);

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
                                  '#${o.orderId} • ${o.customerName} (${o.customerPhone})',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              Text(
                                AppFormatters.formatPrice(o.totalAmount),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Shop: ${o.shopName} • Area: ${o.deliveryAreaName} • ${o.paymentMethod.value.toUpperCase()} (${o.paymentStatus.value})',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          if (o.landmark.isNotEmpty || o.deliverySlot.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              [
                                if (o.landmark.isNotEmpty) 'Landmark: ${o.landmark}',
                                if (o.deliverySlot.isNotEmpty) 'Slot: ${o.deliverySlot}',
                              ].join(' • '),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (o.upiTransactionRef.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: o.paymentStatus == PaymentStatus.paid ||
                                        o.paymentStatus == PaymentStatus.verified
                                    ? AppColors.secondarySoft
                                    : AppColors.orangeSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 15,
                                    color: o.paymentStatus == PaymentStatus.paid ||
                                            o.paymentStatus == PaymentStatus.verified
                                        ? AppColors.inStock
                                        : AppColors.orangeDark,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'UPI UTR: ${o.upiTransactionRef}'
                                      '${o.paymentStatus == PaymentStatus.submitted ? ' (Verify!)' : ''}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: o.paymentStatus == PaymentStatus.paid ||
                                                o.paymentStatus == PaymentStatus.verified
                                            ? AppColors.inStock
                                            : AppColors.orangeDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (o.deliveryBoyName != null &&
                              o.deliveryBoyName!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.delivery_dining_rounded,
                                  size: 16,
                                  color: AppColors.inStock,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Delivery Boy: ${o.deliveryBoyName}'
                                    '${(o.deliveryBoyPhone?.isNotEmpty ?? false) ? ' (${o.deliveryBoyPhone})' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.inStock,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 180,
                                child: DropdownButtonFormField<OrderStatus>(
                                  initialValue: o.status,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Order Status',
                                  ),
                                  items: OrderStatus.values
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(
                                            s.value.replaceAll('_', ' '),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (next) {
                                    if (next != null && next != o.status) {
                                      ref
                                          .read(orderRepositoryProvider)
                                          .updateOrderStatus(
                                            actorUid: adminUid,
                                            actorRole: actorRole,
                                            order: o,
                                            nextStatus: next,
                                          );
                                    }
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 170,
                                child: DropdownButtonFormField<PaymentStatus>(
                                  initialValue: o.paymentStatus,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Payment Status',
                                  ),
                                  items: PaymentStatus.values
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(
                                            s.value,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (next) {
                                    if (next != null &&
                                        next != o.paymentStatus) {
                                      ref
                                          .read(orderRepositoryProvider)
                                          .updatePaymentStatus(
                                            actorUid: adminUid,
                                            actorRole: actorRole,
                                            order: o,
                                            nextPaymentStatus: next,
                                          );
                                    }
                                  },
                                ),
                              ),
                              if (canAssignBoy &&
                                  actor != null &&
                                  candidateBoys.isNotEmpty)
                                SizedBox(
                                  width: 220,
                                  child: DropdownButtonFormField<String>(
                                    key: ValueKey(
                                      'assign_${o.orderId}_${o.deliveryBoyId ?? ''}',
                                    ),
                                    initialValue: candidateBoys.any(
                                            (b) => b.uid == o.deliveryBoyId)
                                        ? o.deliveryBoyId
                                        : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Assign Delivery Boy',
                                      prefixIcon: Icon(
                                        Icons.delivery_dining_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    hint: const Text('Select rider'),
                                    items: candidateBoys
                                        .map(
                                          (b) => DropdownMenuItem<String>(
                                            value: b.uid,
                                            child: Text(
                                              b.assignedAreas.any((id) =>
                                                      id.toLowerCase() ==
                                                      o.deliveryAreaId
                                                          .toLowerCase())
                                                  ? '${b.displayName} ✓'
                                                  : '${b.displayName} (${b.assignedAreas.join(',')})',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (boyUid) {
                                      if (boyUid == null ||
                                          boyUid == o.deliveryBoyId) {
                                        return;
                                      }
                                      final chosen = candidateBoys
                                          .where((b) => b.uid == boyUid)
                                          .firstOrNull;
                                      if (chosen != null) {
                                        _assignDeliveryBoy(
                                          actor: actor,
                                          order: o,
                                          boy: chosen,
                                        );
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
