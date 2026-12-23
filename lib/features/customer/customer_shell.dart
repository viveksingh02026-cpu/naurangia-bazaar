import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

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

    final portalLabel = profile != null && profile.isAdmin
        ? strings.adminPortal
        : (profile != null && profile.isVerifiedSeller
            ? strings.sellerPortal
            : strings.staffLogin);

    void openPortal() {
      if (profile != null && profile.isAdmin) {
        context.go('/admin');
      } else if (profile != null && profile.isVerifiedSeller) {
        context.go('/seller');
      } else {
        context.go('/login');
      }
    }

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
          if (isWide)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: openPortal,
                icon: const Icon(Icons.person_outline_rounded, size: 18),
                label: Text(portalLabel),
              ),
            )
          else
            IconButton(
              tooltip: portalLabel,
              onPressed: openPortal,
              icon: const Icon(Icons.person_outline_rounded),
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
