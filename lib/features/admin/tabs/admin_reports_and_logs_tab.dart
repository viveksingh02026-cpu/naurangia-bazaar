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
  String _selectedShopId = 'all';

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(adminAuditLogsProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Price & Stock Update Reports',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedShopId,
                  decoration: const InputDecoration(
                    labelText: 'Filter by Shop',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All Shops'),
                    ),
                    ...shops.map(
                      (s) => DropdownMenuItem(
                        value: s.shopId,
                        child: Text(s.name),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedShopId = v);
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: logsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load price update history: $e',
              onRetry: () => ref.invalidate(adminAuditLogsProvider),
            ),
            data: (logs) {
              final reportLogs = logs.where((l) {
                final isPriceOrStock = l.action == 'price_update' ||
                    l.action == 'stock_update' ||
                    l.action == 'product_create';
                if (!isPriceOrStock) return false;
                if (_selectedShopId != 'all' && l.shopId != _selectedShopId) {
                  return false;
                }
                return true;
              }).toList();

              if (reportLogs.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.assessment_outlined,
                  title: 'No price updates recorded',
                  subtitle:
                      'Price and stock updates submitted by sellers appear here automatically.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: reportLogs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final log = reportLogs[index];
                  final shopName =
                      shopsById[log.shopId]?.name ?? log.shopId ?? 'Market';
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(
                          Icons.currency_rupee_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        log.summary,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '$shopName • ${log.action} • ${AppFormatters.formatRelativeTime(log.timestamp)}',
                      ),
                      trailing: log.newValue != null
                          ? Text(
                              log.newValue!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            )
                          : null,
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

class AdminAuditLogsTab extends ConsumerStatefulWidget {
  const AdminAuditLogsTab({super.key});

  @override
  ConsumerState<AdminAuditLogsTab> createState() => _AdminAuditLogsTabState();
}

class _AdminAuditLogsTabState extends ConsumerState<AdminAuditLogsTab> {
  String _actionFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(adminAuditLogsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Audit Logs',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              for (final filter in [
                'all',
                'price_update',
                'stock_update',
                'product_moderate',
                'shop_status',
                'seller_status',
              ])
                ChoiceChip(
                  label: Text(filter == 'all' ? 'All' : filter),
                  selected: _actionFilter == filter,
                  onSelected: (_) => setState(() => _actionFilter = filter),
                ),
            ],
          ),
        ),
        Expanded(
          child: logsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load audit logs: $e',
              onRetry: () => ref.invalidate(adminAuditLogsProvider),
            ),
            data: (logs) {
              final filtered = _actionFilter == 'all'
                  ? logs
                  : logs.where((l) => l.action == _actionFilter).toList();
              if (filtered.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.history_rounded,
                  title: 'No audit events yet',
                  subtitle:
                      'All price, stock, shop, seller, and settings changes are recorded here.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final log = filtered[index];
                  return Card(
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        log.actorRole == UserRole.admin
                            ? Icons.admin_panel_settings_outlined
                            : Icons.storefront_outlined,
                        color: log.actorRole == UserRole.admin
                            ? AppColors.primary
                            : AppColors.secondary,
                      ),
                      title: Text(
                        log.summary,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${log.actorRole.value.toUpperCase()} • ${log.action} • ${log.entityType}:${log.entityId} • ${AppFormatters.formatRelativeTime(log.timestamp)}',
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
