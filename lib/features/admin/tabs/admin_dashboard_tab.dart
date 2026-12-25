import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';
import 'package:naurangia_bazaar/features/admin/widgets/admin_charts.dart';

class AdminDashboardTab extends ConsumerWidget {
  const AdminDashboardTab({
    super.key,
    required this.onSelectSection,
  });

  final ValueChanged<int> onSelectSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final shopsAsync = ref.watch(adminShopsProvider);
    final productsAsync = ref.watch(adminProductsProvider);
    final ordersAsync = ref.watch(adminOrdersProvider);
    final categories =
        ref.watch(adminCategoriesProvider).value ?? const <MarketCategory>[];
    final banners =
        ref.watch(adminBannersProvider).value ?? const <AdBanner>[];

    if (shopsAsync.isLoading && productsAsync.isLoading) {
      return const AppLoadingState(message: 'Loading live market analytics...');
    }

    if (shopsAsync.hasError) {
      return AppErrorState(
        message: 'Unable to load dashboard stats: ${shopsAsync.error}',
        onRetry: () => ref.invalidate(adminShopsProvider),
      );
    }

    final shops = shopsAsync.value ?? const <Shop>[];
    final products = productsAsync.value ?? const <Product>[];
    final orders = ordersAsync.value ?? const <BazaarOrder>[];

    final verifiedShops = shops.where((s) => s.isPubliclyVisible).length;
    final pendingShops = shops
        .where((s) =>
            !s.isApproved &&
            s.effectiveVerificationStatus != VerificationStatus.rejected)
        .toList();
    final pendingProducts = products
        .where((p) => p.approvalStatus == ProductApprovalStatus.pending)
        .toList();
    final validOrders =
        orders.where((o) => o.status != OrderStatus.cancelled).toList();
    final totalRevenue = validOrders.fold<double>(
      0.0,
      (total, o) => total + o.totalAmount,
    );

    // Build real 7-day sales chart points from live orders
    final now = DateTime.now();
    final salesPoints = List<SalesDayPoint>.generate(7, (idx) {
      final day = now.subtract(Duration(days: 6 - idx));
      final dayTotal = validOrders.where((o) {
        final dt = o.createdAt;
        if (dt == null) return false;
        return dt.year == day.year && dt.month == day.month && dt.day == day.day;
      }).fold<double>(0.0, (t, o) => t + o.totalAmount);
      return SalesDayPoint(
        label: DateFormat('E').format(day),
        amount: dayTotal,
      );
    });

    // Build real category donut slices from products
    final catColors = [
      AppColors.primary,
      AppColors.secondary,
      AppColors.orange,
      AppColors.blue,
      AppColors.red,
    ];
    final catMap = {for (final c in categories) c.categoryId: c.nameEn};
    final catCounts = <String, int>{};
    for (final p in products) {
      final label = catMap[p.categoryId] ??
          (p.categoryId.isNotEmpty ? p.categoryId : 'General');
      catCounts.update(label, (c) => c + 1, ifAbsent: () => 1);
    }
    final sortedCats = catCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final categorySlices = sortedCats.asMap().entries.map((entry) {
      return CategorySlice(
        label: entry.value.key,
        count: entry.value.value,
        color: catColors[entry.key % catColors.length],
      );
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // 4 Solid Gradient KPI Cards (100% Real Data)
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 960
                ? 4
                : (constraints.maxWidth >= 560 ? 2 : 1);
            return GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: cols == 1 ? 124 : 138,
              ),
              children: [
                _GradientKpiCard(
                  gradient: AppColors.purpleGradient,
                  icon: Icons.storefront_rounded,
                  label: 'Total Shops',
                  value: '${shops.length}',
                  subtitle: '$verifiedShops active • ${pendingShops.length} pending',
                  onTap: () => onSelectSection(1),
                ),
                _GradientKpiCard(
                  gradient: AppColors.greenGradient,
                  icon: Icons.inventory_2_rounded,
                  label: 'Total Products',
                  value: '${products.length}',
                  subtitle: '${pendingProducts.length} pending approval',
                  onTap: () => onSelectSection(2),
                ),
                _GradientKpiCard(
                  gradient: AppColors.orangeGradient,
                  icon: Icons.shopping_bag_rounded,
                  label: 'Total Orders',
                  value: '${orders.length}',
                  subtitle: '${validOrders.length} active/completed',
                  onTap: () => onSelectSection(3),
                ),
                _GradientKpiCard(
                  gradient: AppColors.blueGradient,
                  icon: Icons.currency_rupee_rounded,
                  label: 'Total Revenue',
                  value: AppFormatters.formatPrice(totalRevenue),
                  subtitle: 'Live marketplace total',
                  onTap: () => onSelectSection(7),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 18),
        // Sales Overview Line Chart + Top Categories Donut Chart
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 820;
            final salesCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Sales Overview (Last 7 Days)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => onSelectSection(7),
                          child: const Text('Full Reports'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AdminSalesLineChart(points: salesPoints),
                  ],
                ),
              ),
            );
            final donutCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Top Categories',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AdminCategoryDonutChart(slices: categorySlices),
                  ],
                ),
              ),
            );

            if (!sideBySide) {
              return Column(
                children: [salesCard, const SizedBox(height: 14), donutCard],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: salesCard),
                const SizedBox(width: 14),
                Expanded(flex: 2, child: donutCard),
              ],
            );
          },
        ),

        const SizedBox(height: 18),
        // Pending Approvals + Recent Orders
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 820;
            final approvalsCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Pending Approvals (${pendingShops.length + pendingProducts.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => onSelectSection(
                            pendingShops.isNotEmpty ? 1 : 2,
                          ),
                          child: const Text('Manage'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (pendingShops.isEmpty && pendingProducts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Center(
                          child: Text(
                            'All seller applications and products are reviewed.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else ...[
                      for (final shop in pendingShops.take(3))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.orangeSoft,
                            child: Icon(
                              Icons.storefront_rounded,
                              color: AppColors.orangeDark,
                            ),
                          ),
                          title: Text(
                            'Seller: ${shop.name}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${shop.ownerName} • ${shop.areaName}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Approve Shop',
                                onPressed: () => ref
                                    .read(shopRepositoryProvider)
                                    .setShopApprovalAndActive(
                                      adminUid: adminUid,
                                      shop: shop,
                                      isApproved: true,
                                      isActive: true,
                                    ),
                                icon: const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.secondary,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Reject Shop',
                                onPressed: () => ref
                                    .read(shopRepositoryProvider)
                                    .setShopApprovalAndActive(
                                      adminUid: adminUid,
                                      shop: shop,
                                      isApproved: false,
                                      isActive: false,
                                      verificationStatus:
                                          VerificationStatus.rejected,
                                      rejectionReason: 'Incomplete verification details',
                                    ),
                                icon: const Icon(
                                  Icons.cancel_rounded,
                                  color: AppColors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final p in pendingProducts.take(4))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: BazaarImage(
                            imageUrl: p.imageUrl,
                            width: 40,
                            height: 40,
                            borderRadius: 10,
                            fallbackIcon: Icons.inventory_2_outlined,
                          ),
                          title: Text(
                            '${p.brand} ${p.name}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${AppFormatters.formatPrice(p.price)} • ${p.formattedPack}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Approve Product',
                                onPressed: () => ref
                                    .read(productRepositoryProvider)
                                    .reviewProductApproval(
                                      adminUid: adminUid,
                                      product: p,
                                      status: ProductApprovalStatus.approved,
                                    ),
                                icon: const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.secondary,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Reject Product',
                                onPressed: () => ref
                                    .read(productRepositoryProvider)
                                    .reviewProductApproval(
                                      adminUid: adminUid,
                                      product: p,
                                      status: ProductApprovalStatus.rejected,
                                      note: 'Did not meet listing guidelines',
                                    ),
                                icon: const Icon(
                                  Icons.cancel_rounded,
                                  color: AppColors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            );

            final ordersCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Recent Orders',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextButton(
                          onPressed: () => onSelectSection(3),
                          child: const Text('All Orders'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (orders.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Center(
                          child: Text(
                            'No customer orders recorded yet.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      for (final o in orders.take(5))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${o.customerName} → ${o.shopName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            '${o.deliveryAreaName} • ${AppFormatters.formatRelativeTime(o.createdAt)}',
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppFormatters.formatPrice(o.totalAmount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary,
                                ),
                              ),
                              Text(
                                o.status.value.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.secondaryDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            );

            if (!sideBySide) {
              return Column(
                children: [approvalsCard, const SizedBox(height: 14), ordersCard],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: approvalsCard),
                const SizedBox(width: 14),
                Expanded(child: ordersCard),
              ],
            );
          },
        ),

        const SizedBox(height: 18),
        // Manage Banners + Quick Actions Grid
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Offers & Banners (${banners.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => onSelectSection(4),
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 17),
                      label: const Text('Manage Banners'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _QuickShortcutPill(
                      icon: Icons.storefront_rounded,
                      label: 'Approve Sellers',
                      onTap: () => onSelectSection(1),
                    ),
                    _QuickShortcutPill(
                      icon: Icons.fact_check_rounded,
                      label: 'Approve Products',
                      onTap: () => onSelectSection(2),
                    ),
                    _QuickShortcutPill(
                      icon: Icons.location_city_rounded,
                      label: 'Area Management',
                      onTap: () => onSelectSection(5),
                    ),
                    _QuickShortcutPill(
                      icon: Icons.category_rounded,
                      label: 'Categories',
                      onTap: () => onSelectSection(6),
                    ),
                    _QuickShortcutPill(
                      icon: Icons.support_agent_rounded,
                      label: 'Support Tickets',
                      onTap: () => onSelectSection(9),
                    ),
                    _QuickShortcutPill(
                      icon: Icons.notifications_active_rounded,
                      label: 'Send Alert',
                      onTap: () => onSelectSection(10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GradientKpiCard extends StatelessWidget {
  const _GradientKpiCard({
    required this.gradient,
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final LinearGradient gradient;
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.5,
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

class _QuickShortcutPill extends StatelessWidget {
  const _QuickShortcutPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label),
    );
  }
}
