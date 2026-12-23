import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminProductsTab extends ConsumerStatefulWidget {
  const AdminProductsTab({super.key});

  @override
  ConsumerState<AdminProductsTab> createState() => _AdminProductsTabState();
}

class _AdminProductsTabState extends ConsumerState<AdminProductsTab> {
  String _search = '';
  String _statusFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(adminProductsProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final strings = ref.watch(appStringsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search product, brand, or shop...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                ),
              ),
              ChoiceChip(
                label: const Text('All'),
                selected: _statusFilter == 'all',
                onSelected: (_) => setState(() => _statusFilter = 'all'),
              ),
              ChoiceChip(
                label: const Text('Visible'),
                selected: _statusFilter == 'active',
                onSelected: (_) => setState(() => _statusFilter = 'active'),
              ),
              ChoiceChip(
                label: const Text('Blocked / Hidden'),
                selected: _statusFilter == 'blocked',
                onSelected: (_) => setState(() => _statusFilter = 'blocked'),
              ),
            ],
          ),
        ),
        Expanded(
          child: productsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load products: $e',
              onRetry: () => ref.invalidate(adminProductsProvider),
            ),
            data: (products) {
              final filtered = products.where((p) {
                final shopName = shopsById[p.shopId]?.name ?? '';
                if (_statusFilter == 'active' &&
                    (!p.isActive || p.isModeratedBlocked)) {
                  return false;
                }
                if (_statusFilter == 'blocked' &&
                    (p.isActive && !p.isModeratedBlocked)) {
                  return false;
                }
                if (_search.isEmpty) return true;
                return '${p.name} ${p.brand} $shopName'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No products found',
                  subtitle: 'Seller catalog items will appear here for moderation.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final p = filtered[index];
                  final shopName = shopsById[p.shopId]?.name ?? p.shopId;
                  final isApprovedVisible = p.isActive && !p.isModeratedBlocked;

                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: BazaarImage(
                        imageUrl: p.imageUrl,
                        width: 52,
                        height: 52,
                        fallbackIcon: Icons.shopping_bag_outlined,
                      ),
                      title: Text(
                        '${p.brand} ${p.name} (${p.formattedPack})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            '$shopName • ${AppFormatters.formatPrice(p.price)} • Updated ${AppFormatters.formatRelativeTime(p.updatedAt)}',
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              StockBadge(status: p.stockStatus, strings: strings),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isApprovedVisible
                                      ? AppColors.inStockBg
                                      : AppColors.outOfStockBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  p.isModeratedBlocked
                                      ? 'Blocked by Admin'
                                      : (p.isActive ? 'Visible' : 'Seller Hidden'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isApprovedVisible
                                        ? AppColors.inStock
                                        : AppColors.outOfStock,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () async {
                          await ref
                              .read(productRepositoryProvider)
                              .moderateProduct(
                                adminUid: adminUid,
                                product: p,
                                isActive: !isApprovedVisible,
                              );
                        },
                        child: Text(isApprovedVisible ? 'Block' : 'Approve'),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
