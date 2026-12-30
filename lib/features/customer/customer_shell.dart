import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/naurangia_logo.dart';
import 'package:naurangia_bazaar/core/widgets/system_lock_view.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';

class CustomerShell extends ConsumerStatefulWidget {
  const CustomerShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  final String currentPath;
  final Widget child;

  @override
  ConsumerState<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends ConsumerState<CustomerShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressAt;

  String get currentPath => widget.currentPath;
  Widget get child => widget.child;

  int _selectedIndexForPath(String path) {
    if (path.startsWith('/categories')) return 1;
    if (path.startsWith('/shops')) return 2;
    if (path.startsWith('/compare')) return 3;
    if (path.startsWith('/account')) return 4;
    if (path.startsWith('/cart') || path.startsWith('/basket')) return -1;
    return 0;
  }

  void _handleBackPress(BuildContext context, AppStrings strings) {
    final scaffoldState = _scaffoldKey.currentState;
    if (scaffoldState != null && scaffoldState.isDrawerOpen) {
      scaffoldState.closeDrawer();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (currentPath != '/') {
      context.go('/');
      return;
    }
    final now = DateTime.now();
    if (_lastBackPressAt == null ||
        now.difference(_lastBackPressAt!) > const Duration(seconds: 2)) {
      _lastBackPressAt = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              strings.isHindi
                  ? 'बाहर निकलने के लिए फिर से Back दबाएं'
                  : 'Press back again to exit',
            ),
          ),
        );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final settings = ref.watch(publicSettingsProvider).value;
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final controls = ref.watch(uiControlsProvider).value ??
        UiControlsConfig.defaults();

    final isAdminViewer = profile?.isAdmin ?? false;
    if (controls.global.requiresForceUpdate(AppConfig.appVersion) &&
        !isAdminViewer) {
      return SystemLockView(
        isForceUpdate: true,
        minAppVersion: controls.global.minAppVersion,
        message: controls.global.forceUpdateMessage,
      );
    }
    if (controls.global.isMaintenanceBlockedForRole(
      isSeller: profile?.isVerifiedSeller ?? false,
      isAdmin: isAdminViewer,
    )) {
      return SystemLockView(
        isForceUpdate: false,
        message: controls.global.maintenanceMessage,
      );
    }

    final ordersEnabled = ref.watch(enableOrdersProvider) &&
        controls.customer.enableCartCheckout;
    final cartCount = ordersEnabled ? ref.watch(basketItemCountProvider) : 0;
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);

    final selectedArea =
        areas.where((a) => a.areaId == selectedAreaId).firstOrNull;
    final etaMinutes = selectedArea?.deliveryMinutes ??
        (settings?.defaultDeliveryMinutes ?? 45);
    final deliveryEnabled = (settings?.deliveryEnabled ?? true) &&
        (selectedArea?.deliveryEnabled ?? true) &&
        controls.isFeatureEnabled(
          'customer.countdown',
          areaId: selectedArea?.areaId,
        );
    final compareEnabled = controls.customer.showPriceComparison;
    final helpChatEnabled = controls.customer.showHelpChatFab;

    final selectedIndex = _selectedIndexForPath(currentPath);
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final routes = ['/', '/categories', '/shops', '/compare', '/account'];

    final bodyContent = Column(
      children: [
        if (controls.global.announcementEnabled &&
            controls.global.announcementText.trim().isNotEmpty)
          GlobalAnnouncementBar(text: controls.global.announcementText),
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPress(context, strings);
      },
      child: Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.canvas,
      drawer: _CustomerMenuDrawer(
        strings: strings,
        profile: profile,
        areas: areas,
        selectedAreaId: selectedAreaId,
        selectedArea: selectedArea,
        useCdnCatalog: ref.watch(useCdnCatalogProvider),
        deliveryEnabled: deliveryEnabled,
        etaMinutes: etaMinutes,
        ordersEnabled: ordersEnabled,
        compareEnabled: compareEnabled,
        helpChatEnabled: helpChatEnabled,
        cartCount: cartCount,
        onSelectArea: (id) =>
            ref.read(selectedAreaIdProvider.notifier).select(id),
        onToggleLocale: () => ref.read(localeProvider.notifier).toggle(),
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 68,
        shape: const Border(),
        centerTitle: true,
        leadingWidth: 48,
        leading: Builder(
          builder: (ctx) => IconButton(
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(ctx).openDrawer(),
            icon: const Icon(
              Icons.menu_rounded,
              color: AppColors.textPrimary,
              size: 26,
            ),
          ),
        ),
        title: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.go('/'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: NaurangiaHeaderLogo(strings: strings),
          ),
        ),
        actions: [
          IconButton(
            tooltip: strings.refresh,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            onPressed: () => refreshCustomerCatalog(ref),
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.textPrimary,
              size: 23,
            ),
          ),
          IconButton(
            tooltip: 'Notifications',
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            onPressed: () => context.go('/account'),
            icon: Badge.count(
              count: unreadNotifications,
              isLabelVisible: unreadNotifications > 0,
              backgroundColor: AppColors.red,
              textStyle: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
              child: const Icon(
                Icons.notifications_none_rounded,
                color: AppColors.textPrimary,
                size: 25,
              ),
            ),
          ),
          if (ordersEnabled)
            IconButton(
              tooltip: strings.cart,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onPressed: () => context.go('/cart'),
              icon: Badge.count(
                count: cartCount,
                isLabelVisible: cartCount > 0,
                backgroundColor: AppColors.red,
                textStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
                child: const Icon(
                  Icons.shopping_cart_outlined,
                  color: AppColors.textPrimary,
                  size: 24,
                ),
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: selectedIndex >= 0 ? selectedIndex : 0,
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
                      icon: const Icon(Icons.local_offer_outlined),
                      selectedIcon: const Icon(Icons.local_offer_rounded),
                      label: Text(strings.deals),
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
          : _ReferenceBottomNavBar(
              selectedIndex: selectedIndex,
              strings: strings,
              onTap: (idx) => context.go(routes[idx]),
            ),
      ),
    );
  }
}

class _ReferenceBottomNavBar extends StatelessWidget {
  const _ReferenceBottomNavBar({
    required this.selectedIndex,
    required this.strings,
    required this.onTap,
  });

  final int selectedIndex;
  final AppStrings strings;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      height: 62 + bottomInset,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFECEAEF), width: 1)),
        boxShadow: [
          BoxShadow(
            color: Color(0x121C1917),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Row(
            children: [
              _NavTabItem(
                label: strings.home,
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                isSelected: selectedIndex == 0,
                onTap: () => onTap(0),
              ),
              _NavTabItem(
                label: strings.categories,
                icon: Icons.grid_view_outlined,
                selectedIcon: Icons.grid_view_rounded,
                isSelected: selectedIndex == 1,
                onTap: () => onTap(1),
              ),
              const Expanded(child: SizedBox()),
              _NavTabItem(
                label: strings.deals,
                icon: Icons.local_offer_outlined,
                selectedIcon: Icons.local_offer_rounded,
                isSelected: selectedIndex == 3,
                onTap: () => onTap(3),
              ),
              _NavTabItem(
                label: strings.account,
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
                isSelected: selectedIndex == 4,
                onTap: () => onTap(4),
              ),
            ],
          ),
          // Raised center circular purple 'Shop' button
          Positioned(
            top: -16,
            child: GestureDetector(
              onTap: () => onTap(2),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6E1CE0), Color(0xFF540CA8)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  border: Border.all(color: Colors.white, width: 3.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.30),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.storefront_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      strings.shops,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primary : const Color(0xFF1F1F2E);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Icon(
                isSelected ? selectedIcon : icon,
                color: color,
                size: 23,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  height: 1.1,
                ),
              ),
              const Spacer(),
              Container(
                width: 48,
                height: 3,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerMenuDrawer extends StatelessWidget {
  const _CustomerMenuDrawer({
    required this.strings,
    required this.profile,
    required this.areas,
    required this.selectedAreaId,
    required this.selectedArea,
    required this.useCdnCatalog,
    required this.deliveryEnabled,
    required this.etaMinutes,
    required this.ordersEnabled,
    required this.compareEnabled,
    required this.helpChatEnabled,
    required this.cartCount,
    required this.onSelectArea,
    required this.onToggleLocale,
  });

  final AppStrings strings;
  final AppUser? profile;
  final List<MarketArea> areas;
  final String selectedAreaId;
  final MarketArea? selectedArea;
  final bool useCdnCatalog;
  final bool deliveryEnabled;
  final int etaMinutes;
  final bool ordersEnabled;
  final bool compareEnabled;
  final bool helpChatEnabled;
  final int cartCount;
  final ValueChanged<String> onSelectArea;
  final VoidCallback onToggleLocale;

  @override
  Widget build(BuildContext context) {
    void goRoute(String path) {
      Navigator.of(context).pop();
      context.go(path);
    }

    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF47099A), Color(0xFF6B18DF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const NaurangiaAppLogo(
                        size: 44,
                        borderRadius: 12,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.brandName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              selectedArea != null
                                  ? '📍 ${selectedArea!.localizedName(strings.languageCode)}'
                                  : strings.locationSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (deliveryEnabled)
                        _DeliveryCountdownBadge(
                          minutes: etaMinutes,
                          label: strings.deliveryIn,
                        ),
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: onToggleLocale,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.translate_rounded,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                strings.isHindi ? 'EN' : 'हि',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (areas.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  strings.selectArea,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (!useCdnCatalog)
                      ChoiceChip(
                        label: Text(strings.allAreas),
                        selected: selectedAreaId == 'all',
                        onSelected: (_) => onSelectArea('all'),
                      ),
                    for (final area in areas)
                      ChoiceChip(
                        label: Text(area.localizedName(strings.languageCode)),
                        selected: selectedAreaId == area.areaId,
                        onSelected: (_) => onSelectArea(area.areaId),
                      ),
                  ],
                ),
              ),
              const Divider(height: 22),
            ],
            ListTile(
              leading: const Icon(Icons.home_rounded, color: AppColors.primary),
              title: Text(strings.home),
              onTap: () => goRoute('/'),
            ),
            ListTile(
              leading: const Icon(Icons.grid_view_rounded),
              title: Text(strings.categories),
              onTap: () => goRoute('/categories'),
            ),
            ListTile(
              leading: const Icon(Icons.storefront_rounded),
              title: Text(strings.browseAllShops),
              onTap: () => goRoute('/shops'),
            ),
            if (compareEnabled)
              ListTile(
                leading: const Icon(Icons.local_offer_rounded),
                title: Text('${strings.deals} (${strings.comparePrices})'),
                onTap: () => goRoute('/compare'),
              ),
            if (ordersEnabled)
              ListTile(
                leading: const Icon(Icons.shopping_cart_outlined),
                title: Text(strings.cart),
                trailing: cartCount > 0
                    ? CircleAvatar(
                        radius: 11,
                        backgroundColor: AppColors.red,
                        child: Text(
                          '$cartCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : null,
                onTap: () => goRoute('/cart'),
              ),
            ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: Text(strings.account),
              onTap: () => goRoute('/account'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.ondemand_video_rounded),
              title: Text(strings.howToUseApp),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/how-to-use');
              },
            ),
            ListTile(
              leading: const Icon(Icons.campaign_outlined),
              title: Text(strings.localUpdatesTitle),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/updates');
              },
            ),
            if (helpChatEnabled)
              ListTile(
                leading: const Icon(
                  Icons.support_agent_rounded,
                  color: AppColors.primary,
                ),
                title: Text(strings.helpSupport),
                onTap: () {
                  Navigator.of(context).pop();
                  showSupportChatSheet(context);
                },
              ),
            if (profile != null &&
                (profile!.isAdmin || profile!.isVerifiedSeller)) ...[
              const Divider(),
              ListTile(
                leading: Icon(
                  profile!.isAdmin
                      ? Icons.admin_panel_settings_rounded
                      : Icons.store_mall_directory_rounded,
                  color: AppColors.secondaryDark,
                ),
                title: Text(
                  profile!.isAdmin ? strings.adminPortal : strings.sellerPortal,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () =>
                    goRoute(profile!.isAdmin ? '/admin' : '/seller'),
              ),
            ],
          ],
        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.secondarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_shipping_rounded,
            color: AppColors.secondaryDark,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            '${widget.label} ${_formatClock(_remainingSeconds)}',
            style: const TextStyle(
              color: AppColors.secondaryDark,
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
