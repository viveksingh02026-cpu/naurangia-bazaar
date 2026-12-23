import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminDashboardTab extends ConsumerWidget {
  const AdminDashboardTab({
    super.key,
    required this.onSelectSection,
  });

  final ValueChanged<int> onSelectSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopsAsync = ref.watch(adminShopsProvider);
    final usersAsync = ref.watch(adminUsersProvider);
    final productsAsync = ref.watch(adminProductsProvider);
    final categoriesAsync = ref.watch(adminCategoriesProvider);
    final logsAsync = ref.watch(adminAuditLogsProvider);

    if (shopsAsync.isLoading ||
        usersAsync.isLoading ||
        productsAsync.isLoading ||
        categoriesAsync.isLoading) {
      return const AppLoadingState(message: 'Loading market statistics...');
    }

    if (shopsAsync.hasError) {
      return AppErrorState(
        message: 'Unable to load market statistics: ${shopsAsync.error}',
        onRetry: () => ref.invalidate(adminShopsProvider),
      );
    }

    final shops = shopsAsync.value ?? const <Shop>[];
    final users = usersAsync.value ?? const <AppUser>[];
    final products = productsAsync.value ?? const <Product>[];
    final categories = categoriesAsync.value ?? const <MarketCategory>[];
    final logs = logsAsync.value ?? const <AuditLog>[];

    final approvedShops = shops.where((s) => s.isPubliclyVisible).length;
    final pendingOrSuspendedShops = shops.length - approvedShops;
    final activeSellers =
        users.where((u) => u.role == UserRole.seller && u.isActive).length;
    final activeProducts =
        products.where((p) => p.isActive && !p.isModeratedBlocked).length;
    final outOfStockProducts =
        products.where((p) => p.stockStatus == StockStatus.outOfStock).length;
    final priceUpdates =
        logs.where((l) => l.action == 'price_update').take(8).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Market Overview',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Live operational statistics for Naurangia Chauraha marketplace',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossCount = constraints.maxWidth >= 960
                ? 4
                : (constraints.maxWidth >= 560 ? 2 : 1);
            return GridView.count(
              crossAxisCount: crossCount,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: crossCount == 1 ? 3.2 : 2.1,
              children: [
                _StatCard(
                  icon: Icons.storefront_rounded,
                  color: AppColors.primary,
                  label: 'Approved Shops',
                  value: '$approvedShops',
                  subtitle: '$pendingOrSuspendedShops pending/inactive',
                  onTap: () => onSelectSection(1),
                ),
                _StatCard(
                  icon: Icons.badge_outlined,
                  color: AppColors.secondary,
                  label: 'Active Sellers',
                  value: '$activeSellers',
                  subtitle: '${users.where((u) => u.role == UserRole.seller).length} total accounts',
                  onTap: () => onSelectSection(2),
                ),
                _StatCard(
                  icon: Icons.inventory_2_outlined,
                  color: AppColors.inStock,
                  label: 'Live Products',
                  value: '$activeProducts',
                  subtitle: '$outOfStockProducts out of stock',
                  onTap: () => onSelectSection(3),
                ),
                _StatCard(
                  icon: Icons.category_outlined,
                  color: AppColors.lowStock,
                  label: 'Categories',
                  value: '${categories.where((c) => c.isActive).length}',
                  subtitle: '${categories.length} total categories',
                  onTap: () => onSelectSection(4),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.trending_up_rounded,
                        color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Recent Price Updates',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onSelectSection(5),
                      child: const Text('Full Report'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (priceUpdates.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No price changes recorded yet.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                  )
                else
                  ...priceUpdates.map(
                    (log) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const CircleAvatar(
                        radius: 16,
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(
                          Icons.currency_rupee_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(log.summary),
                      subtitle: Text(
                        [
                          if (log.previousValue != null)
                            'From ${log.previousValue}',
                          if (log.newValue != null) 'To ${log.newValue}',
                          AppFormatters.formatRelativeTime(log.timestamp),
                        ].join(' • '),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis,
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
