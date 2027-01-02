import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_spotlight_and_feed_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/naurangia_logo.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_ai_review_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_areas_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_banners_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_categories_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_control_center_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_dashboard_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_delivery_boys_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_notifications_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_orders_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_products_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_reports_and_logs_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_reviews_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_sellers_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_settings_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_support_tickets_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_upi_delivery_settings_tab.dart';

class AdminShellScreen extends ConsumerStatefulWidget {
  const AdminShellScreen({super.key});

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen> {
  int _selectedSectionId = 0;
  bool _migrationTriggered = false;

  void _triggerLegacyMigrationOnce() {
    if (_migrationTriggered) return;
    _migrationTriggered = true;
    Future<void>.microtask(() async {
      final count = await ref.read(settingsRepositoryProvider).migrateLegacyV1Data();
      if (count > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upgraded $count existing v1 record(s) cleanly to v2 schema.'),
          ),
        );
      }
    });
  }

  Future<void> _confirmSignOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout from Admin Panel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await ref.read(authRepositoryProvider).signOut();
      if (mounted) context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    if (profileAsync.isLoading) {
      return const Scaffold(body: AppLoadingState());
    }
    final profile = profileAsync.value;
    if (profile == null || !profile.isAdmin) {
      return const Scaffold(
        body: AppEmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Admin access required',
          subtitle: 'Only authorized Admins can manage the marketplace.',
        ),
      );
    }
    if (profile.isSuperAdmin) {
      _triggerLegacyMigrationOnce();
    }

    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final products =
        ref.watch(adminProductsProvider).value ?? const <Product>[];
    final tickets =
        ref.watch(adminTicketsProvider).value ?? const <SupportTicket>[];
    final notifications =
        ref.watch(adminNotificationsProvider).value ?? const <AppNotification>[];
    final aiReviewItems =
        ref.watch(adminAiReviewQueueProvider).value ?? const <ProductImportItem>[];

    final pendingShopCount = shops
        .where((s) =>
            !s.isApproved &&
            s.effectiveVerificationStatus != VerificationStatus.rejected)
        .length;
    final pendingProdCount = products
        .where((p) => p.approvalStatus == ProductApprovalStatus.pending)
        .length;
    final openTicketCount = tickets
        .where((t) =>
            t.status == TicketStatus.open || t.status == TicketStatus.inProgress)
        .length;
    final unreadCount = notifications.where((n) => !n.isRead).length;
    final aiReviewQueueCount = aiReviewItems.length;

    final orders = ref.watch(adminOrdersProvider).value ?? const <BazaarOrder>[];
    final pendingOrderCount = orders
        .where((o) =>
            o.status == OrderStatus.pending || o.status == OrderStatus.placed)
        .length;
    final allUsers = ref.watch(adminUsersProvider).value ?? const <AppUser>[];
    final activeDeliveryBoysCount = allUsers
        .where((u) =>
            u.role == UserRole.deliveryBoy && u.adminStatus != 'suspended')
        .length;

    final isDesktop = MediaQuery.sizeOf(context).width >= 960;
    final isSuperAdmin = profile.isSuperAdmin;

    final allSections = <({
      int id,
      String group,
      String label,
      IconData icon,
      int? badge,
      bool allowed,
    })>[
      // Operations
      (
        id: 0,
        group: 'OPERATIONS',
        label: 'Dashboard',
        icon: Icons.dashboard_rounded,
        badge: null,
        allowed: true,
      ),
      (
        id: 3,
        group: 'OPERATIONS',
        label: 'Orders Management',
        icon: Icons.shopping_bag_rounded,
        badge: pendingOrderCount > 0 ? pendingOrderCount : null,
        allowed: profile.hasPermission(AdminPermissionKeys.manageOrders),
      ),
      (
        id: 15,
        group: 'OPERATIONS',
        label: 'Delivery Boys',
        icon: Icons.delivery_dining_rounded,
        badge: activeDeliveryBoysCount > 0 ? activeDeliveryBoysCount : null,
        allowed: isSuperAdmin,
      ),
      (
        id: 1,
        group: 'OPERATIONS',
        label: 'Manage Sellers',
        icon: Icons.storefront_rounded,
        badge: pendingShopCount > 0 ? pendingShopCount : null,
        allowed: profile.hasPermission(AdminPermissionKeys.approveShops),
      ),
      (
        id: 2,
        group: 'OPERATIONS',
        label: 'Manage Products',
        icon: Icons.inventory_2_rounded,
        badge: pendingProdCount > 0 ? pendingProdCount : null,
        allowed: profile.hasPermission(AdminPermissionKeys.approveProducts),
      ),
      (
        id: 12,
        group: 'OPERATIONS',
        label: 'AI Product Review',
        icon: Icons.auto_awesome_rounded,
        badge: aiReviewQueueCount > 0 ? aiReviewQueueCount : null,
        allowed: profile.hasPermission(AdminPermissionKeys.reviewAiImports),
      ),
      // Storefront
      (
        id: 4,
        group: 'STOREFRONT',
        label: 'Offers & Banners',
        icon: Icons.campaign_rounded,
        badge: null,
        allowed: profile.hasPermission(AdminPermissionKeys.manageBanners),
      ),
      (
        id: 5,
        group: 'STOREFRONT',
        label: 'Area Management',
        icon: Icons.location_on_rounded,
        badge: null,
        allowed: profile.hasPermission(AdminPermissionKeys.manageAreas),
      ),
      (
        id: 6,
        group: 'STOREFRONT',
        label: 'Categories Management',
        icon: Icons.category_rounded,
        badge: null,
        allowed: profile.hasPermission(AdminPermissionKeys.manageCategories),
      ),
      (
        id: 13,
        group: 'STOREFRONT',
        label: 'Bazaar Spotlight & Feed',
        icon: Icons.auto_stories_rounded,
        badge: null,
        allowed: profile.hasPermission(AdminPermissionKeys.manageSpotlight),
      ),
      // System
      (
        id: 14,
        group: 'SYSTEM',
        label: 'Control Center',
        icon: Icons.tune_rounded,
        badge: null,
        allowed: isSuperAdmin ||
            profile.hasPermission(AdminPermissionKeys.toggleCustomerUiSections) ||
            profile.hasPermission(AdminPermissionKeys.manageAreaOverrides) ||
            profile.hasPermission(AdminPermissionKeys.manageSellerOverrides),
      ),
      (
        id: 16,
        group: 'SYSTEM',
        label: 'UPI & Delivery Settings',
        icon: Icons.qr_code_2_rounded,
        badge: null,
        allowed: isSuperAdmin,
      ),
      (
        id: 7,
        group: 'SYSTEM',
        label: 'Reports & Analytics',
        icon: Icons.analytics_rounded,
        badge: null,
        allowed: profile.hasPermission(AdminPermissionKeys.viewReports),
      ),
      (
        id: 8,
        group: 'SYSTEM',
        label: 'Reviews & Ratings',
        icon: Icons.star_rounded,
        badge: null,
        allowed: profile.hasPermission(AdminPermissionKeys.moderateReviews),
      ),
      (
        id: 9,
        group: 'SYSTEM',
        label: 'Support Tickets',
        icon: Icons.support_agent_rounded,
        badge: openTicketCount > 0 ? openTicketCount : null,
        allowed: profile.hasPermission(AdminPermissionKeys.handleSupport),
      ),
      (
        id: 10,
        group: 'SYSTEM',
        label: 'Notifications',
        icon: Icons.notifications_rounded,
        badge: unreadCount > 0 ? unreadCount : null,
        allowed: profile.hasPermission(AdminPermissionKeys.sendNotifications),
      ),
      (
        id: 11,
        group: 'SYSTEM',
        label: 'Settings',
        icon: Icons.settings_rounded,
        badge: null,
        allowed: isSuperAdmin,
      ),
    ];

    final sections = allSections.where((s) => s.allowed).toList(growable: false);
    final selectedSection = sections.firstWhere(
      (s) => s.id == _selectedSectionId,
      orElse: () => sections.first,
    );

    final activePage = switch (selectedSection.id) {
      0 => AdminDashboardTab(
          onSelectSection: (id) {
            if (sections.any((s) => s.id == id)) {
              setState(() => _selectedSectionId = id);
            }
          },
        ),
      1 => const AdminSellersTab(),
      2 => const AdminProductsTab(),
      3 => const AdminOrdersTab(),
      4 => const AdminBannersTab(),
      5 => const AdminAreasTab(),
      6 => const AdminCategoriesTab(),
      7 => const AdminPriceReportsTab(),
      8 => const AdminReviewsTab(),
      9 => const AdminSupportTicketsTab(),
      10 => const AdminNotificationsTab(),
      11 => const AdminSettingsTab(),
      12 => const AdminAiReviewTab(),
      14 => const AdminControlCenterTab(),
      15 => const AdminDeliveryBoysTab(),
      16 => const AdminUpiDeliverySettingsTab(),
      _ => const AdminSpotlightAndFeedTab(),
    };

    Widget buildSidebar({bool isDrawer = false}) {
      return SizedBox(
        width: 256,
        child: Material(
          color: AppColors.primaryDark,
          child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                child: Row(
                  children: [
                    const NaurangiaAppLogo(
                      size: 38,
                      borderRadius: 10,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConfig.brandName,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'Control Panel',
                            style: TextStyle(
                              color: Color(0xFFD8B4FE),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12, height: 1),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final groupName in const [
                        'OPERATIONS',
                        'STOREFRONT',
                        'SYSTEM',
                      ])
                        if (sections.any((s) => s.group == groupName)) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                            child: Text(
                              groupName,
                              style: const TextStyle(
                                color: Color(0xFFC4B5FD),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          for (final sec in sections
                              .where((s) => s.group == groupName))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                selected: selectedSection.id == sec.id,
                                selectedTileColor:
                                    Colors.white.withValues(alpha: 0.16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                leading: Icon(
                                  sec.icon,
                                  color: selectedSection.id == sec.id
                                      ? AppColors.secondary
                                      : Colors.white70,
                                  size: 19,
                                ),
                                title: Text(
                                  sec.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: selectedSection.id == sec.id
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.88),
                                    fontWeight: selectedSection.id == sec.id
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                                trailing: sec.badge != null
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: sec.id == 15
                                              ? AppColors.secondaryDark
                                              : AppColors.red,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '${sec.badge}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      )
                                    : null,
                                onTap: () {
                                  setState(() => _selectedSectionId = sec.id);
                                  if (isDrawer) Navigator.of(context).pop();
                                },
                              ),
                            ),
                        ],
                      const Divider(color: Colors.white12, height: 18),
                      ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: const Icon(
                          Icons.lock_reset_rounded,
                          color: Colors.white70,
                          size: 19,
                        ),
                        title: const Text(
                          'Change Password',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        onTap: () {
                          if (isDrawer) Navigator.of(context).pop();
                          context.push('/change-password');
                        },
                      ),
                      ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: const Icon(
                          Icons.logout_rounded,
                          color: Color(0xFFFCA5A5),
                          size: 19,
                        ),
                        title: const Text(
                          'Logout',
                          style: TextStyle(
                            color: Color(0xFFFCA5A5),
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        onTap: () {
                          if (isDrawer) Navigator.of(context).pop();
                          _confirmSignOut();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.secondary,
                      child: Text(
                        profile.displayName.isNotEmpty
                            ? profile.displayName[0].toUpperCase()
                            : 'A',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            profile.isSuperAdmin ? 'Super Admin' : 'Admin',
                            style: const TextStyle(
                              color: AppColors.secondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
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

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        title: Row(
          children: [
            Expanded(
              child: Text(
                selectedSection.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
            if (isDesktop) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  profile.isSuperAdmin
                      ? 'Super Admin'
                      : (profile.isAreaManager
                          ? 'Area Mgr (${profile.assignedAreas.join(',')})'
                          : 'Sub-Admin'),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 3.5,
                    backgroundColor: AppColors.secondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isDesktop ? 'System Online' : 'Online',
                    style: const TextStyle(
                      color: AppColors.inStock,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Text(
                  DateFormat('EEE, dd MMM yyyy').format(DateTime.now()),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          if (sections.any((s) => s.id == 10))
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => setState(() => _selectedSectionId = 10),
              icon: Badge.count(
                count: unreadCount,
                isLabelVisible: unreadCount > 0,
                backgroundColor: AppColors.red,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: isDesktop ? null : Drawer(child: buildSidebar(isDrawer: true)),
      body: isDesktop
          ? Row(
              children: [
                buildSidebar(),
                Expanded(child: activePage),
              ],
            )
          : activePage,
    );
  }
}
