import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';

class CustomerShopsScreen extends ConsumerStatefulWidget {
  const CustomerShopsScreen({super.key});

  @override
  ConsumerState<CustomerShopsScreen> createState() =>
      _CustomerShopsScreenState();
}

class _CustomerShopsScreenState extends ConsumerState<CustomerShopsScreen> {
  String _search = '';
  bool _openOnly = false;

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final shopsAsync = ref.watch(publicShopsProvider);
    final products =
        ref.watch(publicProductsProvider).value ?? const <Product>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.approvedShops,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 320,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: strings.isHindi
                            ? 'दुकान या पता खोजें...'
                            : 'Search shops in Naurangia...',
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) =>
                          setState(() => _search = v.trim().toLowerCase()),
                    ),
                  ),
                  FilterChip(
                    label: Text(strings.openNow),
                    selected: _openOnly,
                    onSelected: (v) => setState(() => _openOnly = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: shopsAsync.when(
            loading: () => AppLoadingState(message: strings.loading),
            error: (e, _) => AppErrorState(
              message: strings.errorGeneric,
              retryLabel: strings.retry,
              onRetry: () => ref.invalidate(publicShopsProvider),
            ),
            data: (shops) {
              final filtered = shops.where((s) {
                if (_openOnly && !s.isOpen) return false;
                if (_search.isEmpty) return true;
                return '${s.name} ${s.nameHi} ${s.ownerName} ${s.address} ${s.landmark}'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return AppEmptyState(
                  icon: Icons.storefront_outlined,
                  title: strings.noShopsFound,
                  subtitle: strings.priceNote,
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final shop = filtered[index];
                  final count = products
                      .where((p) =>
                          p.shopId == shop.shopId &&
                          p.isActive &&
                          !p.isModeratedBlocked)
                      .length;
                  return CustomerShopCard(
                    shop: shop,
                    productCount: count,
                    strings: strings,
                    onTap: () => context.go('/shops/${shop.shopId}'),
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
