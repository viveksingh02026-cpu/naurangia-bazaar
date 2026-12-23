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
import 'package:naurangia_bazaar/features/seller/seller_product_form_dialog.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerProductsTab extends ConsumerStatefulWidget {
  const SellerProductsTab({
    super.key,
    required this.sellerUid,
    required this.shopId,
    required this.stockQuickView,
  });

  final String sellerUid;
  final String shopId;
  final bool stockQuickView;

  @override
  ConsumerState<SellerProductsTab> createState() => _SellerProductsTabState();
}

class _SellerProductsTabState extends ConsumerState<SellerProductsTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(sellerProductsProvider(widget.shopId));
    final categories =
        ref.watch(activeCategoriesProvider).value ?? const <MarketCategory>[];
    final strings = ref.watch(appStringsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: TextField(
                  decoration: InputDecoration(
                    hintText: strings.isHindi
                        ? 'अपना उत्पाद या ब्रांड खोजें...'
                        : 'Search your products...',
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                ),
              ),
              if (!widget.stockQuickView)
                FilledButton.icon(
                  onPressed: () => showSellerProductFormDialog(
                    context: context,
                    ref: ref,
                    sellerUid: widget.sellerUid,
                    shopId: widget.shopId,
                    categories: categories,
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    strings.isHindi ? 'नया उत्पाद जोड़ें' : 'Add Product',
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: productsAsync.when(
            loading: () => AppLoadingState(message: strings.loading),
            error: (e, _) => AppErrorState(
              message: '${strings.errorGeneric}\n$e',
              retryLabel: strings.retry,
              onRetry: () =>
                  ref.invalidate(sellerProductsProvider(widget.shopId)),
            ),
            data: (products) {
              final filtered = products.where((p) {
                if (_search.isEmpty) return true;
                return '${p.name} ${p.nameHi} ${p.brand}'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: strings.isHindi
                      ? 'अभी कोई उत्पाद नहीं जुड़ा है'
                      : 'No products added yet',
                  subtitle: strings.isHindi
                      ? 'अपनी दुकान का पहला उत्पाद और दाम जोड़ें।'
                      : 'Add your first product so Naurangia customers can find your shop prices.',
                  action: FilledButton.icon(
                    onPressed: () => showSellerProductFormDialog(
                      context: context,
                      ref: ref,
                      sellerUid: widget.sellerUid,
                      shopId: widget.shopId,
                      categories: categories,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      strings.isHindi ? 'पहला उत्पाद जोड़ें' : 'Add First Product',
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final product = filtered[index];
                  return _SellerProductCard(
                    product: product,
                    strings: strings,
                    sellerUid: widget.sellerUid,
                    categories: categories,
                    stockQuickView: widget.stockQuickView,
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

class _SellerProductCard extends ConsumerWidget {
  const _SellerProductCard({
    required this.product,
    required this.strings,
    required this.sellerUid,
    required this.categories,
    required this.stockQuickView,
  });

  final Product product;
  final AppStrings strings;
  final String sellerUid;
  final List<MarketCategory> categories;
  final bool stockQuickView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBlocked = product.isModeratedBlocked;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BazaarImage(
                  imageUrl: product.imageUrl,
                  width: 60,
                  height: 60,
                  fallbackIcon: Icons.shopping_bag_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${product.brand} ${product.localizedName(strings.languageCode)}',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${product.formattedPack} • ${AppFormatters.formatPrice(product.price)}',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StockBadge(
                            status: product.stockStatus,
                            strings: strings,
                          ),
                          if (isBlocked)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.outOfStockBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                strings.isHindi
                                    ? 'एडमिन द्वारा रोका गया'
                                    : 'Blocked by Admin',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.outOfStock,
                                ),
                              ),
                            )
                          else if (!product.isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                strings.isHindi ? 'छिपा हुआ' : 'Hidden',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!isBlocked) ...[
              const SizedBox(height: 12),
              if (stockQuickView)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: StockStatus.values.map((status) {
                    final selected = product.stockStatus == status;
                    return ChoiceChip(
                      label: Text(strings.stockLabel(status)),
                      selected: selected,
                      onSelected: selected
                          ? null
                          : (_) async {
                              await ref
                                  .read(productRepositoryProvider)
                                  .quickUpdatePriceAndStock(
                                    actorUid: sellerUid,
                                    actorRole: UserRole.seller,
                                    previous: product,
                                    newPrice: product.price,
                                    newStockStatus: status,
                                  );
                            },
                    );
                  }).toList(),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => _openQuickPriceDialog(context, ref),
                      icon: const Icon(Icons.currency_rupee_rounded, size: 18),
                      label: Text(
                        strings.isHindi ? 'दाम बदलें' : 'Update Price',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showSellerProductFormDialog(
                        context: context,
                        ref: ref,
                        sellerUid: sellerUid,
                        shopId: product.shopId,
                        categories: categories,
                        existing: product,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(strings.isHindi ? 'संपादित करें' : 'Edit'),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openQuickPriceDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final formKey = GlobalKey<FormState>();
    final priceCtrl = TextEditingController(text: product.price.toString());
    var stockStatus = product.stockStatus;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                strings.isHindi
                    ? 'दाम व स्टॉक अपडेट करें'
                    : 'Update Price & Stock',
              ),
              content: SizedBox(
                width: 380,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${product.brand} ${product.name} (${product.formattedPack})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: priceCtrl,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              strings.isHindi ? 'नया दाम (₹)' : 'New Price (₹)',
                          prefixIcon: const Icon(Icons.currency_rupee_rounded),
                        ),
                        validator: (v) {
                          final val = double.tryParse(v?.trim() ?? '');
                          if (val == null || val < 0) {
                            return 'Enter valid price >= 0';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<StockStatus>(
                        initialValue: stockStatus,
                        decoration: InputDecoration(
                          labelText: strings.isHindi ? 'स्टॉक' : 'Stock',
                        ),
                        items: StockStatus.values
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(strings.stockLabel(s)),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => stockStatus = v);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(dialogContext).pop(),
                  child: Text(strings.isHindi ? 'रद्द करें' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() => saving = true);
                          try {
                            await ref
                                .read(productRepositoryProvider)
                                .quickUpdatePriceAndStock(
                                  actorUid: sellerUid,
                                  actorRole: UserRole.seller,
                                  previous: product,
                                  newPrice: double.parse(priceCtrl.text.trim()),
                                  newStockStatus: stockStatus,
                                );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          } finally {
                            if (context.mounted) {
                              setDialogState(() => saving = false);
                            }
                          }
                        },
                  child: Text(strings.isHindi ? 'अपडेट करें' : 'Update'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
