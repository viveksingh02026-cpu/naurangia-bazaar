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
    final livePendingOrders = orders
        .where((o) =>
            o.status == OrderStatus.pending || o.status == OrderStatus.placed)
        .toList();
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
      padding: const EdgeInsets.all(14),
      children: [
        // Compact 2x2 KPI Grid (4 columns on wide desktop)
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 960 ? 4 : 2;
            return GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 98,
              ),
              children: [
                _CompactKpiCard(
                  icon: Icons.storefront_rounded,
                  iconColor: AppColors.primary,
                  iconBg: AppColors.primarySoft,
                  label: 'Total Shops',
                  value: '${shops.length}',
                  subtitle: '$verifiedShops active • ${pendingShops.length} pending',
                  onTap: () => onSelectSection(1),
                ),
                _CompactKpiCard(
                  icon: Icons.inventory_2_rounded,
                  iconColor: AppColors.inStock,
                  iconBg: AppColors.secondarySoft,
                  label: 'Total Products',
                  value: '${products.length}',
                  subtitle: '${pendingProducts.length} pending approval',
                  onTap: () => onSelectSection(2),
                ),
                _CompactKpiCard(
                  icon: Icons.shopping_bag_rounded,
                  iconColor: AppColors.orangeDark,
                  iconBg: AppColors.orangeSoft,
                  label: 'Total Orders',
                  value: '${orders.length}',
                  subtitle: '${livePendingOrders.length} pending now',
                  onTap: () => onSelectSection(3),
                ),
                _CompactKpiCard(
                  icon: Icons.currency_rupee_rounded,
                  iconColor: AppColors.blue,
                  iconBg: const Color(0xFFE0F2FE),
                  label: 'Total Revenue',
                  value: AppFormatters.formatPrice(totalRevenue),
                  subtitle: '${validOrders.length} valid orders',
                  onTap: () => onSelectSection(7),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 12),
        // Quick Actions Row
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.shopping_bag_rounded,
                    color: AppColors.orangeDark,
                    bg: AppColors.orangeSoft,
                    label: 'Orders',
                    badge: livePendingOrders.length,
                    onTap: () => onSelectSection(3),
                  ),
                ),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.delivery_dining_rounded,
                    color: AppColors.inStock,
                    bg: AppColors.secondarySoft,
                    label: 'Delivery Boys',
                    onTap: () => onSelectSection(15),
                  ),
                ),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.qr_code_2_rounded,
                    color: AppColors.primary,
                    bg: AppColors.primarySoft,
                    label: 'UPI Settings',
                    onTap: () => onSelectSection(16),
                  ),
                ),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.fact_check_rounded,
                    color: AppColors.blue,
                    bg: const Color(0xFFE0F2FE),
                    label: 'Approve Products',
                    badge: pendingProducts.length,
                    onTap: () => onSelectSection(2),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),
        // Live Pending Orders Preview Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.orangeDark,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Live Pending Orders (${livePendingOrders.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onSelectSection(3),
                      child: const Text('Manage All'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (livePendingOrders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          color: AppColors.inStock,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'No pending orders right now. All caught up!',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final o in livePendingOrders.take(4))
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onSelectSection(3),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: o.paymentMethod == PaymentMethod.upi
                                    ? AppColors.primarySoft
                                    : AppColors.orangeSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                o.paymentMethod == PaymentMethod.upi
                                    ? Icons.qr_code_2_rounded
                                    : Icons.payments_outlined,
                                size: 17,
                                color: o.paymentMethod == PaymentMethod.upi
                                    ? AppColors.primary
                                    : AppColors.orangeDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${o.customerName} • ${o.deliveryAreaName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${o.totalItemCount} item(s) • ${o.paymentMethod.value.toUpperCase()}'
                                    '${o.paymentStatus == PaymentStatus.submitted ? ' (UTR submitted)' : ''}'
                                    ' • ${AppFormatters.formatRelativeTime(o.createdAt)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppFormatters.formatPrice(o.totalAmount),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.primary,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.orangeSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    o.status.value.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.orangeDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),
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

class _CompactKpiCard extends StatelessWidget {
  const _CompactKpiCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.color,
    required this.bg,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final Color color;
  final Color bg;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Badge.count(
              count: badge,
              isLabelVisible: badge > 0,
              backgroundColor: AppColors.red,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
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
