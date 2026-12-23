import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_categories_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_dashboard_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_products_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_reports_and_logs_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_sellers_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_settings_tab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_shops_tab.dart';

class AdminShellScreen extends ConsumerStatefulWidget {
  const AdminShellScreen({super.key});

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen> {
  int _selectedIndex = 0;

  static const _destinations = <(String label, IconData icon)>[
    ('Dashboard', Icons.dashboard_outlined),
    ('Shops', Icons.storefront_outlined),
    ('Sellers', Icons.badge_outlined),
    ('Products', Icons.inventory_2_outlined),
    ('Categories', Icons.category_outlined),
    ('Price Reports', Icons.assessment_outlined),
    ('Audit Logs', Icons.history_rounded),
    ('Settings', Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final body = switch (_selectedIndex) {
      0 => AdminDashboardTab(
          onSelectSection: (i) => setState(() => _selectedIndex = i),
        ),
      1 => const AdminShopsTab(),
      2 => const AdminSellersTab(),
      3 => const AdminProductsTab(),
      4 => const AdminCategoriesTab(),
      5 => const AdminPriceReportsTab(),
      6 => const AdminAuditLogsTab(),
      _ => const AdminSettingsTab(),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text('Admin • ${_destinations[_selectedIndex].$1}'),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.public_rounded, size: 18),
            label: const Text('Customer View'),
          ),
          IconButton(
            tooltip: 'Change Password',
            onPressed: () => context.push('/change-password'),
            icon: const Icon(Icons.password_rounded),
          ),
          IconButton(
            tooltip: 'Sign Out',
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) context.go('/');
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      drawer: isWide
          ? null
          : Drawer(
              child: SafeArea(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.admin_panel_settings_rounded,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'NAURANGIA BAZAAR',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(profile?.email ?? 'Market Admin'),
                    ),
                    const Divider(),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _destinations.length,
                        itemBuilder: (context, i) {
                          final item = _destinations[i];
                          return ListTile(
                            leading: Icon(item.$2),
                            title: Text(item.$1),
                            selected: i == _selectedIndex,
                            selectedColor: AppColors.primary,
                            onTap: () {
                              setState(() => _selectedIndex = i);
                              Navigator.of(context).pop();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  extended: MediaQuery.sizeOf(context).width >= 1120,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  destinations: _destinations
                      .map(
                        (d) => NavigationRailDestination(
                          icon: Icon(d.$2),
                          label: Text(d.$1),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}
