import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/features/customer/widgets/community_discovery_widgets.dart';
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
    final useCdn = ref.watch(useCdnCatalogProvider);
    final shopsAsync = ref.watch(publicShopsProvider);
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final needsAreaSelection =
        useCdn && (selectedAreaId.isEmpty || selectedAreaId == 'all');
    final ratingsByShop = ref.watch(shopRatingsByShopIdProvider);
    final products =
        ref.watch(publicProductsProvider).value ?? const <Product>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      strings.approvedShops,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => context.go('/compare'),
                    icon: const Icon(Icons.compare_arrows_rounded, size: 17),
                    label: Text(strings.compare),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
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
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (!useCdn)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(strings.allAreas),
                          selected: selectedAreaId == 'all',
                          onSelected: (_) => ref
                              .read(selectedAreaIdProvider.notifier)
                              .select('all'),
                        ),
                      ),
                    for (final a in areas)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(a.localizedName(strings.languageCode)),
                          selected: selectedAreaId == a.areaId,
                          onSelected: (_) => ref
                              .read(selectedAreaIdProvider.notifier)
                              .select(a.areaId),
                        ),
                      ),
                  ],
                ),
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
              onRetry: () => refreshCustomerCatalog(ref),
            ),
            data: (shops) {
              if (needsAreaSelection) {
                return AppEmptyState(
                  icon: Icons.location_on_outlined,
                  title: strings.selectArea,
                  subtitle: strings.isHindi
                      ? 'ऊपर दिए गए विकल्पों में से अपना क्षेत्र चुनें।'
                      : 'Choose your area above to view nearby shops.',
                );
              }
              final filtered = shops.where((s) {
                if (selectedAreaId != 'all' && s.areaId != selectedAreaId) {
                  return false;
                }
                if (_openOnly && !s.isOpen) return false;
                if (_search.isEmpty) return true;
                return '${s.name} ${s.nameHi} ${s.ownerName} ${s.address} ${s.landmark} ${s.areaName}'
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

              final stories =
                  ref.watch(sellerStoriesProvider).value ??
                  const <BazaarFeedItem>[];
              final showStoriesHeader = stories.isNotEmpty;
              return RefreshIndicator(
                onRefresh: () => refreshCustomerCatalog(ref),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                  itemCount: filtered.length + (showStoriesHeader ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, rawIndex) {
                    if (showStoriesHeader && rawIndex == 0) {
                      return const SellerStoriesStrip(
                        padding: EdgeInsets.only(top: 2, bottom: 4),
                      );
                    }
                    final index = showStoriesHeader ? rawIndex - 1 : rawIndex;
                    final s = filtered[index];
                    final count = products
                        .where((p) => p.shopId == s.shopId && p.isPubliclyVisible)
                        .length;
                    return CustomerShopCard(
                      shop: s,
                      strings: strings,
                      productCount: count,
                      ratingAvg: ratingsByShop[s.shopId]?.avg,
                      ratingCount: ratingsByShop[s.shopId]?.count ?? 0,
                      onTap: () => context.push('/shops/${s.shopId}'),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
