import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';

class CustomerShell extends ConsumerWidget {
  const CustomerShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  final String currentPath;
  final Widget child;

  int _selectedIndexForPath(String path) {
    if (path.startsWith('/categories')) return 1;
    if (path.startsWith('/shops')) return 2;
    if (path.startsWith('/cart') || path.startsWith('/basket')) return 3;
    if (path.startsWith('/account')) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final settings = ref.watch(publicSettingsProvider).value;
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final cartCount = ref.watch(basketItemCountProvider);
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);

    final selectedArea = areas.where((a) => a.areaId == selectedAreaId).firstOrNull;
    final etaMinutes = selectedArea?.deliveryMinutes ??
        (settings?.defaultDeliveryMinutes ?? 45);
    final deliveryEnabled = settings?.deliveryEnabled ?? true;

    final selectedIndex = _selectedIndexForPath(currentPath);
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final routes = ['/','/categories','/shops','/cart','/account'];

    final bodyContent = Column(
      children: [
        if (settings != null && settings.maintenanceMode)
          Container(
            width: double.infinity,
            color: AppColors.orangeSoft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.orangeDark,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.maintenanceNotice,
                    style: const TextStyle(
                      color: AppColors.orangeDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppBreakpoints.maxContentWidth,
              ),
              child: child,
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 8,
        title: InkWell(
          onTap: () => context.go('/'),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.shopping_bag_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      strings.brandName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
                    Text(
                      selectedArea != null
                          ? '📍 ${selectedArea.localizedName(strings.languageCode)}'
                          : strings.locationSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.white.withValues(alpha: 0.88),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (deliveryEnabled)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
              child: _DeliveryCountdownBadge(
                minutes: etaMinutes,
                label: strings.deliveryIn,
              ),
            ),
          if (profile != null)
            IconButton(
              tooltip: 'Notifications',
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: const EdgeInsets.symmetric(horizontal: 2),
              onPressed: () => context.go('/account'),
              icon: Badge.count(
                count: unreadNotifications,
                isLabelVisible: unreadNotifications > 0,
                backgroundColor: AppColors.red,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          IconButton(
            tooltip: strings.isHindi ? 'English' : 'हिन्दी',
            constraints: const BoxConstraints(minWidth: 34, minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            icon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                strings.isHindi ? 'EN' : 'हि',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          if (profile != null && (profile.isAdmin || profile.isVerifiedSeller))
            IconButton(
              tooltip: profile.isAdmin ? strings.adminPortal : strings.sellerPortal,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: const EdgeInsets.symmetric(horizontal: 2),
              onPressed: () =>
                  context.go(profile.isAdmin ? '/admin' : '/seller'),
              icon: Icon(
                profile.isAdmin
                    ? Icons.admin_panel_settings_rounded
                    : Icons.storefront_rounded,
                color: AppColors.secondary,
                size: 20,
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: const SupportChatFab(),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: selectedIndex,
                  backgroundColor: Colors.white,
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: AppColors.primarySoft,
                  selectedIconTheme:
                      const IconThemeData(color: AppColors.primary),
                  selectedLabelTextStyle: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onDestinationSelected: (idx) => context.go(routes[idx]),
                  destinations: [
                    NavigationRailDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home_rounded),
                      label: Text(strings.home),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.grid_view_outlined),
                      selectedIcon: const Icon(Icons.grid_view_rounded),
                      label: Text(strings.categories),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.storefront_outlined),
                      selectedIcon: const Icon(Icons.storefront_rounded),
                      label: Text(strings.shops),
                    ),
                    NavigationRailDestination(
                      icon: Badge.count(
                        count: cartCount,
                        isLabelVisible: cartCount > 0,
                        backgroundColor: AppColors.red,
                        child: const Icon(Icons.shopping_cart_outlined),
                      ),
                      selectedIcon: Badge.count(
                        count: cartCount,
                        isLabelVisible: cartCount > 0,
                        backgroundColor: AppColors.red,
                        child: const Icon(Icons.shopping_cart_rounded),
                      ),
                      label: Text(strings.cart),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.person_outline_rounded),
                      selectedIcon: const Icon(Icons.person_rounded),
                      label: Text(strings.account),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: bodyContent),
              ],
            )
          : bodyContent,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              backgroundColor: Colors.white,
              elevation: 8,
              onDestinationSelected: (idx) => context.go(routes[idx]),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home_rounded, color: AppColors.primary),
                  label: strings.home,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.grid_view_outlined),
                  selectedIcon: const Icon(Icons.grid_view_rounded, color: AppColors.primary),
                  label: strings.categories,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.storefront_outlined),
                  selectedIcon: const Icon(Icons.storefront_rounded, color: AppColors.primary),
                  label: strings.shops,
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: cartCount,
                    isLabelVisible: cartCount > 0,
                    backgroundColor: AppColors.red,
                    child: const Icon(Icons.shopping_cart_outlined),
                  ),
                  selectedIcon: Badge.count(
                    count: cartCount,
                    isLabelVisible: cartCount > 0,
                    backgroundColor: AppColors.red,
                    child: const Icon(Icons.shopping_cart_rounded, color: AppColors.primary),
                  ),
                  label: strings.cart,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.person_outline_rounded),
                  selectedIcon: const Icon(Icons.person_rounded, color: AppColors.primary),
                  label: strings.account,
                ),
              ],
            ),
    );
  }
}

class _DeliveryCountdownBadge extends StatefulWidget {
  const _DeliveryCountdownBadge({
    required this.minutes,
    required this.label,
  });

  final int minutes;
  final String label;

  @override
  State<_DeliveryCountdownBadge> createState() =>
      _DeliveryCountdownBadgeState();
}

class _DeliveryCountdownBadgeState extends State<_DeliveryCountdownBadge> {
  late int _remainingSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.minutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _remainingSeconds =
            _remainingSeconds <= 1 ? widget.minutes * 60 : _remainingSeconds - 1;
      });
    });
  }

  @override
  void didUpdateWidget(covariant _DeliveryCountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minutes != widget.minutes) {
      _remainingSeconds = widget.minutes * 60;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatClock(int totalSecs) {
    final h = (totalSecs ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSecs % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSecs % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_shipping_rounded, color: Colors.white, size: 14),
          const SizedBox(width: 4),
          Text(
            '${widget.label} ${_formatClock(_remainingSeconds)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
