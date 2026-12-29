import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/seller/ai/seller_ai_assistant_screen.dart';
import 'package:naurangia_bazaar/features/seller/seller_product_form_dialog.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerProductsTab extends ConsumerStatefulWidget {
  const SellerProductsTab({
    super.key,
    required this.sellerUid,
    required this.shopId,
    this.stockQuickView = false,
  });

  final String sellerUid;
  final String shopId;
  final bool stockQuickView;

  @override
  ConsumerState<SellerProductsTab> createState() => _SellerProductsTabState();
}

class _SellerProductsTabState extends ConsumerState<SellerProductsTab> {
  String _search = '';
  ProductApprovalStatus? _approvalFilter;

  Future<void> _confirmDelete(Product product, AppStrings strings) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.isHindi ? 'उत्पाद हटाएँ?' : 'Delete Product?'),
        content: Text(
          'Delete "${product.brand} ${product.name}" permanently from your catalog?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(productRepositoryProvider).deleteProduct(
            actorUid: widget.sellerUid,
            actorRole: UserRole.seller,
            product: product,
          );
    }
  }

  Future<void> _openQuickPriceStockDialog(
    BuildContext context,
    Product product,
    AppStrings strings,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _QuickPriceStockDialog(
        sellerUid: widget.sellerUid,
        product: product,
        outerContext: context,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final productsAsync = ref.watch(sellerProductsProvider(widget.shopId));
    final categories =
        ref.watch(activeCategoriesProvider).value ?? const <MarketCategory>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 520;
                  final searchBox = TextField(
                    decoration: InputDecoration(
                      hintText: strings.searchHint,
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                    onChanged: (v) =>
                        setState(() => _search = v.trim().toLowerCase()),
                  );
                  final actionButtons = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FeatureGate(
                        featureKey: 'seller.ai_assist',
                        shopId: widget.shopId,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SellerAiAssistantScreen(
                                overrideSellerUid: widget.sellerUid,
                                overrideShopId: widget.shopId,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                          label: Text(
                            strings.isHindi ? 'AI अपलोड' : 'AI Assist',
                          ),
                        ),
                      ),
                      FeatureGate(
                        featureKey: 'seller.add_edit_products',
                        shopId: widget.shopId,
                        child: FilledButton.icon(
                          onPressed: () => showSellerProductFormDialog(
                            context: context,
                            ref: ref,
                            sellerUid: widget.sellerUid,
                            shopId: widget.shopId,
                            categories: categories,
                          ),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(
                            strings.isHindi ? 'नया जोड़ें' : 'Add New Product',
                          ),
                        ),
                      ),
                    ],
                  );
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        searchBox,
                        const SizedBox(height: 8),
                        actionButtons,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: searchBox),
                      const SizedBox(width: 8),
                      actionButtons,
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(strings.filterAll),
                        selected: _approvalFilter == null,
                        onSelected: (_) =>
                            setState(() => _approvalFilter = null),
                      ),
                    ),
                    for (final s in ProductApprovalStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(strings.approvalLabel(s)),
                          selected: _approvalFilter == s,
                          onSelected: (_) =>
                              setState(() => _approvalFilter = s),
                        ),
                      ),
                  ],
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
                if (_approvalFilter != null &&
                    p.approvalStatus != _approvalFilter) {
                  return false;
                }
                if (_search.isEmpty) return true;
                return '${p.name} ${p.nameHi} ${p.brand}'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: strings.isHindi
                      ? 'कोई उत्पाद नहीं मिला'
                      : 'No products yet',
                  subtitle: strings.isHindi
                      ? 'अपनी दुकान का पहला उत्पाद जोड़ने के लिए "नया जोड़ें" दबाएँ।'
                      : 'Tap "Add New Product" to list products in Naurangia Bazaar.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final product = filtered[index];
                  final (appBg, appFg) = switch (product.approvalStatus) {
                    ProductApprovalStatus.approved =>
                      (AppColors.secondarySoft, AppColors.inStock),
                    ProductApprovalStatus.pending =>
                      (AppColors.orangeSoft, AppColors.orangeDark),
                    ProductApprovalStatus.changesRequested =>
                      (AppColors.blueSoft, AppColors.blueDark),
                    ProductApprovalStatus.rejected =>
                      (AppColors.redSoft, AppColors.red),
                  };

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              BazaarImage(
                                imageUrl: product.imageUrl,
                                width: 58,
                                height: 58,
                                borderRadius: 12,
                                fallbackIcon: Icons.shopping_bag_outlined,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${product.brand} ${product.localizedName(strings.languageCode)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Text(
                                          '${product.formattedPack} • ${AppFormatters.formatPrice(product.price)}',
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        if (product.hasDiscount) ...[
                                          const SizedBox(width: 6),
                                          Text(
                                            AppFormatters.formatPrice(
                                              product.effectiveMrp,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary,
                                              decoration:
                                                  TextDecoration.lineThrough,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: product.isActive,
                                activeThumbColor: AppColors.secondary,
                                onChanged: (v) => ref
                                    .read(productRepositoryProvider)
                                    .toggleProductActive(
                                      actorUid: widget.sellerUid,
                                      actorRole: UserRole.seller,
                                      product: product,
                                      isActive: v,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: appBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  strings.approvalLabel(product.approvalStatus),
                                  style: TextStyle(
                                    color: appFg,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StockBadge(
                                status: product.stockStatus,
                                strings: strings,
                              ),
                              Text(
                                '${product.availableStockCount} units',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (product.approvalNote.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Admin Note: ${product.approvalNote}',
                              style: const TextStyle(
                                color: AppColors.red,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          _openQuickPriceStockDialog(
                                        context,
                                        product,
                                        strings,
                                      ),
                                      icon: const Icon(Icons.bolt_rounded, size: 16),
                                      label: Text(
                                        strings.isHindi
                                            ? 'दाम / स्टॉक'
                                            : 'Price / Stock',
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          showSellerProductFormDialog(
                                        context: context,
                                        ref: ref,
                                        sellerUid: widget.sellerUid,
                                        shopId: widget.shopId,
                                        categories: categories,
                                        existing: product,
                                      ),
                                      icon: const Icon(Icons.edit_outlined, size: 16),
                                      label: Text(
                                        strings.isHindi ? 'संपादित' : 'Edit',
                                      ),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  tooltip: 'Delete Product',
                                  onPressed: () =>
                                      _confirmDelete(product, strings),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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

class _QuickPriceStockDialog extends ConsumerStatefulWidget {
  const _QuickPriceStockDialog({
    required this.sellerUid,
    required this.product,
    required this.outerContext,
  });

  final String sellerUid;
  final Product product;
  final BuildContext outerContext;

  @override
  ConsumerState<_QuickPriceStockDialog> createState() =>
      _QuickPriceStockDialogState();
}

class _QuickPriceStockDialogState extends ConsumerState<_QuickPriceStockDialog> {
  late final TextEditingController _priceCtrl;
  late final TextEditingController _mrpCtrl;
  late final TextEditingController _countCtrl;
  late StockStatus _selectedStatus;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _priceCtrl = TextEditingController(text: widget.product.price.toString());
    _mrpCtrl = TextEditingController(
      text: widget.product.mrp != null ? widget.product.mrp.toString() : '',
    );
    _countCtrl = TextEditingController(
      text: widget.product.availableStockCount.toString(),
    );
    _selectedStatus = widget.product.stockStatus;
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    _mrpCtrl.dispose();
    _countCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final product = widget.product;

    return AlertDialog(
      title: Text(
        strings.isHindi ? 'दाम व स्टॉक अपडेट करें' : 'Update Price & Stock',
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${product.brand} ${product.name} (${product.formattedPack})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _mrpCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'MRP (₹)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: strings.isHindi
                            ? 'नया दाम (₹)'
                            : 'Selling Price (₹)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _countCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.isHindi
                      ? 'स्टॉक संख्या'
                      : 'Available Stock Units',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<StockStatus>(
                initialValue: _selectedStatus,
                decoration: InputDecoration(
                  labelText: strings.isHindi ? 'स्टॉक स्थिति' : 'Stock Status',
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
                  if (v != null) setState(() => _selectedStatus = v);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FeatureGate(
          featureKey: 'seller.price_stock_edit',
          shopId: product.shopId,
          child: FilledButton(
            onPressed: _saving
                ? null
                : () async {
                  final nextPrice = double.tryParse(_priceCtrl.text.trim());
                  final nextMrp = double.tryParse(_mrpCtrl.text.trim());
                  final nextCount = int.tryParse(_countCtrl.text.trim());
                  if (nextPrice == null || nextPrice < 0) {
                    if (widget.outerContext.mounted) {
                      ScaffoldMessenger.of(widget.outerContext).showSnackBar(
                        const SnackBar(
                          content: Text('Enter a valid non-negative price.'),
                        ),
                      );
                    }
                    return;
                  }
                  final messenger = ScaffoldMessenger.of(widget.outerContext);
                  setState(() => _saving = true);
                  try {
                    await ref
                        .read(productRepositoryProvider)
                        .quickUpdatePriceAndStock(
                          actorUid: widget.sellerUid,
                          actorRole: UserRole.seller,
                          previous: product,
                          newPrice: nextPrice,
                          newMrp: nextMrp,
                          newAvailableStockCount: nextCount,
                          newStockStatus: _selectedStatus,
                        );
                    if (context.mounted) Navigator.of(context).pop();
                  } catch (e) {
                    if (mounted) setState(() => _saving = false);
                    messenger.showSnackBar(
                      SnackBar(content: Text('Failed: $e')),
                    );
                  }
                },
          child: Text(_saving ? '...' : strings.saveLabel),
          ),
        ),
      ],
    );
  }
}
