import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/customer/widgets/shopping_list_widgets.dart';

class CustomerCompareScreen extends ConsumerStatefulWidget {
  const CustomerCompareScreen({super.key});

  @override
  ConsumerState<CustomerCompareScreen> createState() =>
      _CustomerCompareScreenState();
}

class _CustomerCompareScreenState extends ConsumerState<CustomerCompareScreen> {
  String _query = '';
  bool _onlyMultiShop = true;

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final shopsAsync = ref.watch(publicShopsProvider);
    final productsAsync = ref.watch(publicProductsProvider);

    if (productsAsync.isLoading && shopsAsync.isLoading) {
      return AppLoadingState(message: strings.loading);
    }

    final shops = shopsAsync.value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};
    final products = productsAsync.value ?? const <Product>[];

    final groups = PriceComparisonEngine.buildGroups(
      products: products,
      shopsById: shopsById,
      query: _query,
      onlyMultiShop: _onlyMultiShop,
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.comparePrices,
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
                        hintText: strings.searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  FilterChip(
                    label: Text(
                      strings.isHindi
                          ? '2+ दुकानों वाले उत्पाद'
                          : '2+ Shops Only',
                    ),
                    selected: _onlyMultiShop,
                    onSelected: (v) => setState(() => _onlyMultiShop = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: groups.isEmpty
              ? AppEmptyState(
                  icon: Icons.compare_arrows_rounded,
                  title: strings.isHindi
                      ? 'तुलना के लिए पर्याप्त उत्पाद नहीं मिले'
                      : 'No comparable items match',
                  subtitle: _onlyMultiShop
                      ? (strings.isHindi
                          ? 'सभी उत्पाद देखने के लिए "2+ दुकानों वाले उत्पाद" फ़िल्टर हटाएँ।'
                          : 'Disable "2+ Shops Only" to see single-shop prices as well.')
                      : strings.priceNote,
                  action: _onlyMultiShop
                      ? OutlinedButton(
                          onPressed: () =>
                              setState(() => _onlyMultiShop = false),
                          child: Text(strings.filterAll),
                        )
                      : null,
                )
              : RefreshIndicator(
                  onRefresh: () => refreshCustomerCatalog(ref),
                  child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: groups.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final group = groups[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${group.brand} ${group.displayName}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        '${group.packLabel} • ${group.shopCount} ${strings.storesOffering}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                if (group.savings > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.inStockBg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      strings.isHindi
                                          ? 'बचत ${AppFormatters.formatPrice(group.savings)}'
                                          : 'Save ${AppFormatters.formatPrice(group.savings)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: AppColors.inStock,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Divider(),
                            ...group.entries.map((entry) {
                              final waNum =
                                  entry.shop.whatsapp.trim().isNotEmpty
                                      ? entry.shop.whatsapp
                                      : entry.shop.phone;
                              return Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: InkWell(
                                            onTap: () => context.go(
                                              '/products/${entry.product.productId}',
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        entry.shop
                                                            .localizedName(
                                                          strings.languageCode,
                                                        ),
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                    if (entry.isLowestPrice) ...[
                                                      const SizedBox(width: 6),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: AppColors
                                                              .secondarySoft,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6),
                                                        ),
                                                        child: Text(
                                                          strings.lowestPrice,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AppColors
                                                                .secondary,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    StockBadge(
                                                      status: entry
                                                          .product.stockStatus,
                                                      strings: strings,
                                                    ),
                                                    Text(
                                                      AppFormatters
                                                          .formatRelativeTime(
                                                        entry.product.updatedAt,
                                                        languageCode: strings
                                                            .languageCode,
                                                      ),
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                              color: AppColors
                                                                  .textMuted),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          AppFormatters.formatPrice(
                                            entry.product.price,
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                                color: entry.isLowestPrice
                                                    ? AppColors.inStock
                                                    : AppColors.textPrimary,
                                              ),
                                        ),
                                        IconButton(
                                          tooltip: strings.callShop,
                                          onPressed: () =>
                                              ContactLauncher.callPhone(
                                            entry.shop.phone,
                                          ),
                                          icon: const Icon(
                                            Icons.call_outlined,
                                            size: 20,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: strings.whatsappShop,
                                          onPressed: () =>
                                              ContactLauncher.openWhatsApp(
                                            waNum,
                                            message:
                                                'Namaste ${entry.shop.name}, is ${entry.product.brand} ${entry.product.name} (${entry.product.formattedPack}) available?',
                                          ),
                                          icon: const Icon(
                                            Icons.chat_outlined,
                                            size: 20,
                                            color: AppColors.whatsapp,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: ShoppingListActionButton(
                                        product: entry.product,
                                        shop: entry.shop,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                ),
        ),
      ],
    );
  }
}
