import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminPriceReportsTab extends ConsumerStatefulWidget {
  const AdminPriceReportsTab({super.key});

  @override
  ConsumerState<AdminPriceReportsTab> createState() =>
      _AdminPriceReportsTabState();
}

class _AdminPriceReportsTabState extends ConsumerState<AdminPriceReportsTab> {
  int _section = 0; // 0: Sales Analytics, 1: Price Updates, 2: Audit Logs
  String _selectedShopId = 'all';

  @override
  Widget build(BuildContext context) {
    final orders =
        ref.watch(adminOrdersProvider).value ?? const <BazaarOrder>[];
    final logsAsync = ref.watch(adminAuditLogsProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};

    final validOrders =
        orders.where((o) => o.status != OrderStatus.cancelled).toList();
    final now = DateTime.now();

    double revenueSince(Duration span) => validOrders
        .where((o) => o.createdAt != null && now.difference(o.createdAt!) <= span)
        .fold<double>(0.0, (t, o) => t + o.totalAmount);

    final dailySales = revenueSince(const Duration(days: 1));
    final weeklySales = revenueSince(const Duration(days: 7));
    final monthlySales = revenueSince(const Duration(days: 30));
    final totalRevenue =
        validOrders.fold<double>(0.0, (t, o) => t + o.totalAmount);

    final sellerSales = <String, ({String name, int orders, double total})>{};
    final productSales = <String, ({String name, int qty, double total})>{};
    for (final o in validOrders) {
      final prev = sellerSales[o.shopId];
      sellerSales[o.shopId] = (
        name: o.shopName,
        orders: (prev?.orders ?? 0) + 1,
        total: (prev?.total ?? 0.0) + o.totalAmount,
      );
      for (final item in o.items) {
        final pPrev = productSales[item.productId];
        productSales[item.productId] = (
          name: '${item.brand} ${item.productName}',
          qty: (pPrev?.qty ?? 0) + item.quantity,
          total: (pPrev?.total ?? 0.0) + item.lineTotal,
        );
      }
    }
    final topSellers = sellerSales.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    final topProducts = productSales.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Reports & Analytics',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              ChoiceChip(
                label: const Text('Sales & Revenue'),
                selected: _section == 0,
                onSelected: (_) => setState(() => _section = 0),
              ),
              ChoiceChip(
                label: const Text('Price Updates'),
                selected: _section == 1,
                onSelected: (_) => setState(() => _section = 1),
              ),
              ChoiceChip(
                label: const Text('Audit Logs'),
                selected: _section == 2,
                onSelected: (_) => setState(() => _section = 2),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_section) {
            0 => ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 820 ? 5 : 2;
                      return GridView.count(
                        crossAxisCount: cols,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.75,
                        children: [
                          _ReportTile('Daily Sales', AppFormatters.formatPrice(dailySales)),
                          _ReportTile('Weekly Sales', AppFormatters.formatPrice(weeklySales)),
                          _ReportTile('Monthly Sales', AppFormatters.formatPrice(monthlySales)),
                          _ReportTile('Total Orders', '${orders.length}'),
                          _ReportTile('Total Revenue', AppFormatters.formatPrice(totalRevenue)),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Seller-wise Sales',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          if (topSellers.isEmpty)
                            const Text('No completed or active orders yet.')
                          else
                            for (final s in topSellers)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${s.orders} orders'),
                                trailing: Text(
                                  AppFormatters.formatPrice(s.total),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Product-wise Sales',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          if (topProducts.isEmpty)
                            const Text('No product sales recorded yet.')
                          else
                            for (final p in topProducts.take(15))
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${p.qty} units sold'),
                                trailing: Text(
                                  AppFormatters.formatPrice(p.total),
                                  style: const TextStyle(
                                    color: AppColors.secondaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            1 => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedShopId,
                      decoration: const InputDecoration(labelText: 'Filter by Shop'),
                      items: [
                        const DropdownMenuItem(value: 'all', child: Text('All Shops')),
                        ...shops.map(
                          (s) => DropdownMenuItem(value: s.shopId, child: Text(s.name)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedShopId = v);
                      },
                    ),
                  ),
                  Expanded(
                    child: logsAsync.when(
                      loading: () => const AppLoadingState(),
                      error: (e, _) => AppErrorState(message: '$e'),
                      data: (logs) {
                        final filtered = logs.where((l) {
                          final ok = l.action == 'price_update' ||
                              l.action == 'stock_update' ||
                              l.action == 'product_create';
                          if (!ok) return false;
                          if (_selectedShopId != 'all' &&
                              l.shopId != _selectedShopId) {
                            return false;
                          }
                          return true;
                        }).toList();
                        if (filtered.isEmpty) {
                          return const AppEmptyState(
                            icon: Icons.assessment_outlined,
                            title: 'No price updates recorded',
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final log = filtered[idx];
                            final shopName = shopsById[log.shopId]?.name ?? log.shopId ?? '';
                            return Card(
                              child: ListTile(
                                leading: const CircleAvatar(
                                  backgroundColor: AppColors.primarySoft,
                                  child: Icon(Icons.price_change_outlined, color: AppColors.primary),
                                ),
                                title: Text(log.summary, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text(
                                  '$shopName • ${AppFormatters.formatRelativeTime(log.timestamp)}',
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            _ => const AdminAuditLogsTab(),
          },
        ),
      ],
    );
  }
}

class AdminAuditLogsTab extends ConsumerWidget {
  const AdminAuditLogsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(adminAuditLogsProvider);

    return logsAsync.when(
      loading: () => const AppLoadingState(),
      error: (e, _) => AppErrorState(
        message: 'Failed to load audit logs: $e',
        onRetry: () => ref.invalidate(adminAuditLogsProvider),
      ),
      data: (logs) {
        if (logs.isEmpty) {
          return const AppEmptyState(
            icon: Icons.fact_check_outlined,
            title: 'No audit logs yet',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: logs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final log = logs[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: log.actorRole.isAdminLevel
                      ? AppColors.primarySoft
                      : AppColors.secondarySoft,
                  child: Icon(
                    log.actorRole.isAdminLevel
                        ? Icons.admin_panel_settings_outlined
                        : Icons.storefront_outlined,
                    color: log.actorRole.isAdminLevel
                        ? AppColors.primary
                        : AppColors.inStock,
                  ),
                ),
                title: Text(log.summary, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${log.actorRole.value.toUpperCase()} • ${log.action} • ${AppFormatters.formatRelativeTime(log.timestamp)}',
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
