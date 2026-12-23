import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';

class CustomerShell extends ConsumerWidget {
  const CustomerShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  final String currentPath;
  final Widget child;

  int _selectedIndexForPath(String path) {
    if (path.startsWith('/search')) return 1;
    if (path.startsWith('/categories')) return 2;
    if (path.startsWith('/shops')) return 3;
    if (path.startsWith('/compare')) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final authUser = ref.watch(firebaseAuthStateProvider).value;
    final settings = ref.watch(publicSettingsProvider).value;
    final selectedIndex = _selectedIndexForPath(currentPath);
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final routes = ['/', '/search', '/categories', '/shops', '/compare'];
    final destinations = <(String label, IconData icon)>[
      (strings.home, Icons.home_outlined),
      (strings.search, Icons.search_rounded),
      (strings.categories, Icons.grid_view_rounded),
      (strings.shops, Icons.storefront_outlined),
      (strings.compare, Icons.compare_arrows_rounded),
    ];

    final hasPasswordProvider = authUser?.providerData.any(
          (info) => info.providerId == 'password',
        ) ??
        false;

    final bodyContent = Column(
      children: [
        if (settings != null && settings.maintenanceMode)
          Container(
            width: double.infinity,
            color: AppColors.lowStockBg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.lowStock,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.maintenanceNotice,
                    style: const TextStyle(
                      color: AppColors.lowStock,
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
        title: InkWell(
          onTap: () => context.go('/'),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  settings != null && !strings.isHindi
                      ? settings.marketName
                      : strings.brandName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(strings.isHindi ? 'English' : 'हिन्दी'),
          ),
          BasketAppBarButton(strings: strings),
          if (profile == null)
            (isWide
                ? Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/login'),
                      icon: const Icon(Icons.person_outline_rounded, size: 18),
                      label: Text(strings.staffLogin),
                    ),
                  )
                : IconButton(
                    tooltip: strings.staffLogin,
                    onPressed: () => context.go('/login'),
                    icon: const Icon(Icons.person_outline_rounded),
                  ))
          else
            _SignedInAccountMenu(
              profile: profile,
              strings: strings,
              isWide: isWide,
              showChangePassword: hasPasswordProvider,
              onSignOut: () async {
                await ref.read(authRepositoryProvider).signOut();
              },
            ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: selectedIndex,
                  extended: MediaQuery.sizeOf(context).width >= 1080,
                  onDestinationSelected: (i) => context.go(routes[i]),
                  destinations: destinations
                      .map(
                        (d) => NavigationRailDestination(
                          icon: Icon(d.$2),
                          label: Text(d.$1),
                        ),
                      )
                      .toList(),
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
              onDestinationSelected: (i) => context.go(routes[i]),
              destinations: destinations
                  .map(
                    (d) => NavigationDestination(
                      icon: Icon(d.$2),
                      label: d.$1,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _SignedInAccountMenu extends StatelessWidget {
  const _SignedInAccountMenu({
    required this.profile,
    required this.strings,
    required this.isWide,
    required this.showChangePassword,
    required this.onSignOut,
  });

  final AppUser profile;
  final AppStrings strings;
  final bool isWide;
  final bool showChangePassword;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final shortName = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim().split(' ').first
        : strings.accountMenuLabel(profile.role);

    return PopupMenuButton<String>(
      tooltip: strings.accountLogin,
      onSelected: (action) {
        switch (action) {
          case 'basket':
            context.go('/basket');
          case 'admin':
            context.go('/admin');
          case 'seller':
            context.go('/seller');
          case 'password':
            context.push('/change-password');
          case 'logout':
            onSignOut();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile.displayName.isEmpty
                    ? profile.email
                    : profile.displayName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '${strings.accountMenuLabel(profile.role)} • ${profile.email}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'basket',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.shopping_basket_outlined, size: 19),
            title: Text(strings.basket),
          ),
        ),
        if (profile.isAdmin)
          PopupMenuItem<String>(
            value: 'admin',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.admin_panel_settings_outlined, size: 19),
              title: Text(strings.adminPortal),
            ),
          ),
        if (profile.isVerifiedSeller)
          PopupMenuItem<String>(
            value: 'seller',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.store_outlined, size: 19),
              title: Text(strings.sellerPortal),
            ),
          ),
        if (showChangePassword)
          PopupMenuItem<String>(
            value: 'password',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.password_rounded, size: 19),
              title: Text(strings.changePassword),
            ),
          ),
        PopupMenuItem<String>(
          value: 'logout',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(
              Icons.logout_rounded,
              size: 19,
              color: AppColors.outOfStock,
            ),
            title: Text(
              strings.signOut,
              style: const TextStyle(color: AppColors.outOfStock),
            ),
          ),
        ),
      ],
      child: Padding(
        padding: EdgeInsets.only(right: isWide ? 14 : 8, left: 4),
        child: isWide
            ? Chip(
                avatar: const Icon(
                  Icons.account_circle_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                label: Text(shortName),
              )
            : const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.account_circle_rounded,
                  color: AppColors.primary,
                ),
              ),
      ),
    );
  }
}

extension on AppStrings {
  String accountMenuLabel(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return adminPortal;
      case UserRole.seller:
        return sellerPortal;
      case UserRole.customer:
        return customerAccount;
    }
  }
}
