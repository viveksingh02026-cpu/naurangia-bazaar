import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/system_lock_view.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_dashboard_tab.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_orders_tab.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_products_tab.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_profile_tab.dart';

class SellerShellScreen extends ConsumerStatefulWidget {
  const SellerShellScreen({super.key});

  @override
  ConsumerState<SellerShellScreen> createState() => _SellerShellScreenState();
}

class _SellerShellScreenState extends ConsumerState<SellerShellScreen> {
  int _selectedIndex = 0;

  Future<void> _openNotificationsSheet(
    BuildContext context,
    List<AppNotification> items,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: items.isEmpty
            ? const AppEmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'No seller notifications yet',
              )
            : ListView.separated(
                shrinkWrap: true,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (ctx, idx) {
                  final n = items[idx];
                  return ListTile(
                    tileColor:
                        n.isRead ? AppColors.surface : AppColors.primarySoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: const Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      n.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(n.body),
                    onTap: () {
                      final profile =
                          ref.read(currentUserProfileProvider).value;
                      final canMarkRead = profile != null &&
                          (n.recipientUid == profile.uid ||
                              (n.recipientRole == 'seller' &&
                                  n.shopId != null &&
                                  n.shopId == profile.shopId));
                      if (!n.isRead && canMarkRead) {
                        ref
                            .read(notificationRepositoryProvider)
                            .markAsRead(n.notificationId);
                      }
                    },
                  );
                },
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final strings = ref.watch(appStringsProvider);

    if (profileAsync.isLoading) {
      return Scaffold(body: AppLoadingState(message: strings.loading));
    }

    final profile = profileAsync.value;
    if (profile == null || !profile.isVerifiedSeller) {
      return const Scaffold(
        body: AppEmptyState(
          icon: Icons.verified_user_outlined,
          title: 'Seller verification required',
          subtitle: 'Contact the Market Admin to approve your shop.',
        ),
      );
    }

    final controls = ref.watch(uiControlsProvider).valueOrNull ??
        UiControlsConfig.defaults();
    if (controls.global.requiresForceUpdate(AppConfig.appVersion)) {
      return SystemLockView(
        isForceUpdate: true,
        minAppVersion: controls.global.minAppVersion,
        message: controls.global.forceUpdateMessage,
      );
    }
    if (controls.global.isMaintenanceBlockedForRole(
      isSeller: true,
      isAdmin: false,
    )) {
      return SystemLockView(
        isForceUpdate: false,
        message: controls.global.maintenanceMessage,
      );
    }

    final shopId = profile.shopId!;
    final shop = ref.watch(sellerShopProvider(shopId)).value;
    final shopFrozen = (shop?.storefrontPaused ?? false) ||
        controls.overrides.isShopFrozen(shopId);
    final orders =
        ref.watch(sellerOrdersProvider(shopId)).value ?? const <BazaarOrder>[];
    final activeOrderCount = orders
        .where((o) =>
            o.status != OrderStatus.delivered &&
            o.status != OrderStatus.cancelled)
        .length;
    final notifications =
        ref.watch(userNotificationsProvider).value ?? const <AppNotification>[];
    final unreadCount = notifications.where((n) => !n.isRead).length;

    final isWide = MediaQuery.sizeOf(context).width >= 780;

    final rawBody = switch (_selectedIndex) {
      0 => SellerDashboardTab(
          sellerUid: profile.uid,
          shopId: shopId,
          onSwitchTab: (idx) => setState(() => _selectedIndex = idx),
        ),
      1 => SellerProductsTab(
          sellerUid: profile.uid,
          shopId: shopId,
        ),
      2 => SellerOrdersTab(
          sellerUid: profile.uid,
          shopId: shopId,
        ),
      _ => SellerProfileTab(
          sellerUid: profile.uid,
          shopId: shopId,
        ),
    };

    final body = Column(
      children: [
        if (controls.global.announcementEnabled &&
            controls.global.announcementText.trim().isNotEmpty)
          GlobalAnnouncementBar(text: controls.global.announcementText),
        if (shopFrozen)
          Container(
            width: double.infinity,
            color: AppColors.redSoft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: const Row(
              children: [
                Icon(Icons.pause_circle_filled_rounded,
                    color: AppColors.red, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Storefront Paused by Admin: Customers cannot view this shop and seller mutations are locked.',
                    style: TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: rawBody),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        titleSpacing: 14,
        title: Row(
          children: [
            Stack(
              children: [
                BazaarImage(
                  imageUrl: shop?.imageUrl ?? '',
                  width: 36,
                  height: 36,
                  borderRadius: 18,
                  fallbackIcon: Icons.storefront_rounded,
                ),
                const Positioned(
                  right: -1,
                  bottom: -1,
                  child: CircleAvatar(
                    radius: 7,
                    backgroundColor: AppColors.secondary,
                    child: Icon(Icons.check, size: 9, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    strings.isHindi
                        ? 'नौरंगिया बाज़ार विक्रेता पैनल'
                        : 'Naurangia Bazaar Seller Panel',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    shop != null
                        ? '${shop.name} • ${shop.isApproved ? "Verified" : "Pending"}'
                        : 'Verified Seller',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _openNotificationsSheet(context, notifications),
            icon: Badge.count(
              count: unreadCount,
              isLabelVisible: unreadCount > 0,
              backgroundColor: AppColors.red,
              child: const Icon(Icons.notifications_none_rounded, color: Colors.white),
            ),
          ),
          IconButton(
            tooltip: strings.isHindi ? 'English' : 'हिन्दी',
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            icon: Text(
              strings.isHindi ? 'EN' : 'हि',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            tooltip: strings.home,
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.public_rounded),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: AppColors.primarySoft,
                  onDestinationSelected: (v) =>
                      setState(() => _selectedIndex = v),
                  destinations: [
                    NavigationRailDestination(
                      icon: const Icon(Icons.dashboard_outlined),
                      selectedIcon: const Icon(Icons.dashboard_rounded),
                      label: Text(
                        strings.isHindi ? 'डैशबोर्ड' : 'Dashboard',
                      ),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.inventory_2_outlined),
                      selectedIcon: const Icon(Icons.inventory_2_rounded),
                      label: Text(strings.isHindi ? 'उत्पाद' : 'Products'),
                    ),
                    NavigationRailDestination(
                      icon: Badge.count(
                        count: activeOrderCount,
                        isLabelVisible: activeOrderCount > 0,
                        backgroundColor: AppColors.red,
                        child: const Icon(Icons.receipt_long_outlined),
                      ),
                      selectedIcon: Badge.count(
                        count: activeOrderCount,
                        isLabelVisible: activeOrderCount > 0,
                        backgroundColor: AppColors.red,
                        child: const Icon(Icons.receipt_long_rounded),
                      ),
                      label: Text(strings.isHindi ? 'ऑर्डर' : 'Orders'),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.storefront_outlined),
                      selectedIcon: const Icon(Icons.storefront_rounded),
                      label: Text(strings.isHindi ? 'प्रोफ़ाइल' : 'Profile'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (v) => setState(() => _selectedIndex = v),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.dashboard_outlined),
                  selectedIcon: const Icon(Icons.dashboard_rounded, color: AppColors.primary),
                  label: strings.isHindi ? 'डैशबोर्ड' : 'Dashboard',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.inventory_2_outlined),
                  selectedIcon: const Icon(Icons.inventory_2_rounded, color: AppColors.primary),
                  label: strings.isHindi ? 'उत्पाद' : 'Products',
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: activeOrderCount,
                    isLabelVisible: activeOrderCount > 0,
                    backgroundColor: AppColors.red,
                    child: const Icon(Icons.receipt_long_outlined),
                  ),
                  selectedIcon: Badge.count(
                    count: activeOrderCount,
                    isLabelVisible: activeOrderCount > 0,
                    backgroundColor: AppColors.red,
                    child: const Icon(Icons.receipt_long_rounded, color: AppColors.primary),
                  ),
                  label: strings.isHindi ? 'ऑर्डर' : 'Orders',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.person_outline_rounded),
                  selectedIcon: const Icon(Icons.person_rounded, color: AppColors.primary),
                  label: strings.isHindi ? 'प्रोफ़ाइल' : 'Profile',
                ),
              ],
            ),
    );
  }
}
