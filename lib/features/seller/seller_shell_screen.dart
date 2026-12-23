import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_history_tab.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_my_shop_tab.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_products_tab.dart';

class SellerShellScreen extends ConsumerStatefulWidget {
  const SellerShellScreen({super.key});

  @override
  ConsumerState<SellerShellScreen> createState() => _SellerShellScreenState();
}

class _SellerShellScreenState extends ConsumerState<SellerShellScreen> {
  int _selectedIndex = 0;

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
          subtitle: 'Contact the Market Admin to assign your shop.',
        ),
      );
    }

    final shopId = profile.shopId!;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final body = switch (_selectedIndex) {
      0 => SellerProductsTab(
          sellerUid: profile.uid,
          shopId: shopId,
          stockQuickView: false,
        ),
      1 => SellerProductsTab(
          sellerUid: profile.uid,
          shopId: shopId,
          stockQuickView: true,
        ),
      2 => SellerMyShopTab(
          sellerUid: profile.uid,
          shopId: shopId,
        ),
      _ => SellerHistoryTab(shopId: shopId),
    };

    final destinations = <(String label, IconData icon)>[
      (strings.isHindi ? 'मेरे उत्पाद' : 'Products', Icons.inventory_2_outlined),
      (strings.isHindi ? 'स्टॉक व दाम' : 'Stock', Icons.checklist_rounded),
      (strings.isHindi ? 'मेरी दुकान' : 'My Shop', Icons.storefront_outlined),
      (strings.isHindi ? 'इतिहास' : 'History', Icons.history_rounded),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.isHindi ? 'दुकानदार डैशबोर्ड' : 'Seller Dashboard',
        ),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(strings.isHindi ? 'English' : 'हिन्दी'),
          ),
          IconButton(
            tooltip: strings.home,
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.public_rounded),
          ),
          IconButton(
            tooltip: strings.isHindi ? 'पासवर्ड बदलें' : 'Change Password',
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
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  extended: MediaQuery.sizeOf(context).width >= 1040,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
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
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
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
