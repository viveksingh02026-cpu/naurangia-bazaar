import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';

class CustomerBasketScreen extends ConsumerStatefulWidget {
  const CustomerBasketScreen({
    super.key,
    this.embeddedInShell = false,
  });

  final bool embeddedInShell;

  @override
  ConsumerState<CustomerBasketScreen> createState() =>
      _CustomerBasketScreenState();
}

class _CustomerBasketScreenState extends ConsumerState<CustomerBasketScreen> {
  bool _groupByShop = true;

  Future<void> _openCheckoutSheet({
    required BuildContext context,
    required AppUser customer,
    required List<BasketItem> items,
    required Map<String, Product> productsById,
    required Map<String, Shop> shopsById,
    required AppStrings strings,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CheckoutBottomSheet(
        outerContext: context,
        customer: customer,
        items: items,
        productsById: productsById,
        shopsById: shopsById,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    if (!ref.watch(enableOrdersProvider)) {
      final disabledBody = AppEmptyState(
        icon: Icons.storefront_outlined,
        title: strings.browseAllShops,
        subtitle: strings.ordersDisabledNotice,
        action: FilledButton(
          onPressed: () => context.go('/'),
          child: Text(strings.home),
        ),
      );
      if (widget.embeddedInShell) {
        return disabledBody;
      }
      return Scaffold(
        appBar: AppBar(title: Text(strings.home)),
        body: disabledBody,
      );
    }
    final profileAsync = ref.watch(currentUserProfileProvider);
    final basketAsync = ref.watch(userBasketProvider);
    final products =
        ref.watch(publicProductsProvider).value ?? const <Product>[];
    final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];

    final productsById = {for (final p in products) p.productId: p};
    final shopsById = {for (final s in shops) s.shopId: s};

    final body = Center(
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
        child: _buildBody(
          context,
          strings: strings,
          profileAsync: profileAsync,
          basketAsync: basketAsync,
          productsById: productsById,
          shopsById: shopsById,
        ),
      ),
    );

    if (widget.embeddedInShell) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: strings.home,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text(strings.cart),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(
              strings.isHindi ? 'English' : 'हिन्दी',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required AppStrings strings,
    required AsyncValue<AppUser?> profileAsync,
    required AsyncValue<List<BasketItem>> basketAsync,
    required Map<String, Product> productsById,
    required Map<String, Shop> shopsById,
  }) {
    if (profileAsync.isLoading) {
      return AppLoadingState(message: strings.loading);
    }

    final profile = profileAsync.value;
    if (profile == null) {
      return AppEmptyState(
        icon: Icons.shopping_cart_outlined,
        title: strings.signInToSaveTitle,
        subtitle: strings.signInToSaveSubtitle,
        action: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/login?next=%2Fcart'),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(strings.loginOrRegister),
            ),
            OutlinedButton(
              onPressed: () => context.go('/search'),
              child: Text(strings.browseProducts),
            ),
          ],
        ),
      );
    }

    return basketAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: '${strings.errorGeneric}\n$e',
        retryLabel: strings.retry,
        onRetry: () => ref.invalidate(userBasketProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return AppEmptyState(
            icon: Icons.shopping_cart_outlined,
            title: strings.basketEmptyTitle,
            subtitle: strings.basketEmptySubtitle,
            action: FilledButton.icon(
              onPressed: () => context.go('/'),
              icon: const Icon(Icons.storefront_rounded, size: 18),
              label: Text(strings.browseProducts),
            ),
          );
        }

        double estimatedTotal = 0;
        double mrpSavings = 0;
        int checkedCount = 0;
        for (final item in items) {
          final live = productsById[item.productId];
          final unitPrice = live?.price ?? item.savedPrice;
          final mrp = live?.effectiveMrp ?? item.effectiveMrp;
          estimatedTotal += unitPrice * item.quantityCount;
          if (mrp > unitPrice) {
            mrpSavings += (mrp - unitPrice) * item.quantityCount;
          }
          if (item.isChecked) checkedCount += 1;
        }

        final groupedByShop = <String, List<BasketItem>>{};
        for (final item in items) {
          groupedByShop.putIfAbsent(item.shopId, () => <BasketItem>[]).add(item);
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      gradient: AppColors.purpleGradient,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.estimatedTotal,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.85),
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatPrice(estimatedTotal),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (mrpSavings > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Save ${AppFormatters.formatPrice(mrpSavings)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.secondary,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => _openCheckoutSheet(
                              context: context,
                              customer: profile,
                              items: items,
                              productsById: productsById,
                              shopsById: shopsById,
                              strings: strings,
                            ),
                            icon: const Icon(Icons.shopping_bag_rounded),
                            label: Text(
                              '${strings.placeOrder} (${items.length})',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${strings.markedDone}: $checkedCount/${items.length}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              SegmentedButton<bool>(
                                segments: [
                                  ButtonSegment<bool>(
                                    value: true,
                                    label: Text(strings.shopWise),
                                  ),
                                  ButtonSegment<bool>(
                                    value: false,
                                    label: Text(strings.allItemsChecklist),
                                  ),
                                ],
                                selected: <bool>{_groupByShop},
                                onSelectionChanged: (s) =>
                                    setState(() => _groupByShop = s.first),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (checkedCount > 0)
                              OutlinedButton.icon(
                                onPressed: () => _clearChecked(
                                  profile.uid,
                                  items.where((i) => i.isChecked).toList(),
                                ),
                                icon: const Icon(
                                  Icons.cleaning_services_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  '${strings.clearMarked} ($checkedCount)',
                                ),
                              ),
                            TextButton.icon(
                              onPressed: () => _confirmClearAll(
                                context,
                                strings,
                                profile.uid,
                                items,
                              ),
                              icon: const Icon(
                                Icons.delete_sweep_outlined,
                                size: 17,
                                color: AppColors.red,
                              ),
                              label: Text(
                                strings.clearBasket,
                                style: const TextStyle(color: AppColors.red),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          strings.basketDisclaimer,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_groupByShop)
              for (final entry in groupedByShop.entries) ...[
                _ShopBasketGroupCard(
                  uid: profile.uid,
                  shopId: entry.key,
                  shop: shopsById[entry.key],
                  items: entry.value,
                  productsById: productsById,
                  strings: strings,
                ),
                const SizedBox(height: 12),
              ]
            else
              for (final item in items) ...[
                _BasketItemTile(
                  uid: profile.uid,
                  item: item,
                  liveProduct: productsById[item.productId],
                  liveShop: shopsById[item.shopId],
                  strings: strings,
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }

  Future<void> _clearChecked(String uid, List<BasketItem> checked) async {
    await ref.read(basketRepositoryProvider).clearItems(
          uid: uid,
          productIds: checked.map((e) => e.productId).toList(),
        );
  }

  Future<void> _confirmClearAll(
    BuildContext context,
    AppStrings strings,
    String uid,
    List<BasketItem> items,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(strings.clearBasket),
        content: Text(
          strings.isHindi
              ? 'क्या आप कार्ट से सभी ${items.length} सामान हटाना चाहते हैं?'
              : 'Remove all ${items.length} items from your Cart?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.clearBasket),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(basketRepositoryProvider).clearItems(
            uid: uid,
            productIds: items.map((e) => e.productId).toList(),
          );
    }
  }
}

class _ShopBasketGroupCard extends StatelessWidget {
  const _ShopBasketGroupCard({
    required this.uid,
    required this.shopId,
    required this.shop,
    required this.items,
    required this.productsById,
    required this.strings,
  });

  final String uid;
  final String shopId;
  final Shop? shop;
  final List<BasketItem> items;
  final Map<String, Product> productsById;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final shopName = shop?.localizedName(strings.languageCode) ??
        items.first.localizedShopName(strings.languageCode);
    double shopTotal = 0;
    for (final item in items) {
      final live = productsById[item.productId];
      shopTotal += (live?.price ?? item.savedPrice) * item.quantityCount;
    }
    final waTarget = (shop?.whatsapp.trim().isNotEmpty ?? false)
        ? shop!.whatsapp
        : (shop?.phone ?? '');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primarySoft,
                  child: Icon(
                    Icons.storefront_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: shop == null
                        ? null
                        : () => context.push('/shops/$shopId'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shopName.isEmpty ? 'Local Shop' : shopName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${items.length} items • ${AppFormatters.formatPrice(shopTotal)}',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (waTarget.trim().isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () {
                      final lines = items.map((item) {
                        final live = productsById[item.productId];
                        final name = live?.localizedName(strings.languageCode) ??
                            item.localizedProductName(strings.languageCode);
                        final price = live?.price ?? item.savedPrice;
                        final notePart =
                            item.note.isNotEmpty ? ' [${item.note}]' : '';
                        return '- ${item.quantityCount} × ${item.brand} $name (${live?.formattedPack ?? item.unitLabel}) @ ${AppFormatters.formatPrice(price)}$notePart';
                      }).join('\n');
                      final message =
                          'Namaste $shopName,\nMy Naurangia Bazaar list:\n$lines\nTotal: ${AppFormatters.formatPrice(shopTotal)}';
                      ContactLauncher.openWhatsApp(waTarget, message: message);
                    },
                    icon: const Icon(
                      Icons.chat_rounded,
                      size: 16,
                      color: AppColors.whatsapp,
                    ),
                    label: Text(
                      strings.whatsappShopList,
                      style: const TextStyle(color: AppColors.whatsapp),
                    ),
                  ),
              ],
            ),
            const Divider(height: 18),
            for (final item in items) ...[
              _BasketItemTile(
                uid: uid,
                item: item,
                liveProduct: productsById[item.productId],
                liveShop: shop,
                strings: strings,
                embedded: true,
              ),
              if (item != items.last) const Divider(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _BasketItemTile extends ConsumerWidget {
  const _BasketItemTile({
    required this.uid,
    required this.item,
    required this.liveProduct,
    required this.liveShop,
    required this.strings,
    this.embedded = false,
  });

  final String uid;
  final BasketItem item;
  final Product? liveProduct;
  final Shop? liveShop;
  final AppStrings strings;
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final livePrice = liveProduct?.price ?? item.savedPrice;
    final pack = liveProduct?.formattedPack ?? item.unitLabel;
    final name = liveProduct?.localizedName(strings.languageCode) ??
        item.localizedProductName(strings.languageCode);
    final lineTotal = livePrice * item.quantityCount;
    final basketRepo = ref.read(basketRepositoryProvider);

    final inner = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: item.isChecked,
          activeColor: AppColors.secondary,
          onChanged: (v) => basketRepo.toggleChecked(
            uid: uid,
            productId: item.productId,
            isChecked: v ?? false,
          ),
        ),
        BazaarImage(
          imageUrl: liveProduct?.imageUrl ?? item.imageUrl,
          width: 48,
          height: 48,
          borderRadius: 10,
          fallbackIcon: Icons.shopping_bag_outlined,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: liveProduct == null
                    ? null
                    : () => context.push('/products/${item.productId}'),
                child: Text(
                  '${item.brand} $name',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: item.isChecked
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    color: item.isChecked
                        ? AppColors.textSecondary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$pack • ${AppFormatters.formatPrice(livePrice)} × ${item.quantityCount} = ${AppFormatters.formatPrice(lineTotal)}',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (liveProduct == null)
                    Chip(
                      backgroundColor: AppColors.redSoft,
                      label: Text(
                        strings.itemUnavailable,
                        style: const TextStyle(color: AppColors.red, fontSize: 11),
                      ),
                    )
                  else
                    StockBadge(status: liveProduct!.stockStatus, strings: strings),
                  if (item.note.isNotEmpty)
                    Chip(
                      backgroundColor: AppColors.primarySoft,
                      label: Text(
                        item.note,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => basketRepo.setQuantity(
                                  uid: uid,
                                  productId: item.productId,
                                  quantityCount: item.quantityCount - 1,
                                ),
                                icon: const Icon(Icons.remove_rounded, size: 17),
                              ),
                              Text(
                                '${item.quantityCount}',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => basketRepo.setQuantity(
                                  uid: uid,
                                  productId: item.productId,
                                  quantityCount: item.quantityCount + 1,
                                ),
                                icon: const Icon(Icons.add_rounded, size: 17),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _openNoteDialog(context, ref, basketRepo),
                          icon: const Icon(Icons.edit_note_rounded, size: 17),
                          label: Text(
                            item.note.isEmpty ? strings.addNote : strings.editNote,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      tooltip: strings.removeFromBasket,
                      onPressed: () => basketRepo.removeItem(
                        uid: uid,
                        productId: item.productId,
                      ),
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
      ],
    );

    if (embedded) return inner;
    return Card(
      child: Padding(padding: const EdgeInsets.all(12), child: inner),
    );
  }

  Future<void> _openNoteDialog(
    BuildContext context,
    WidgetRef ref,
    dynamic basketRepo,
  ) async {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => _CartNoteDialog(
        uid: uid,
        productId: item.productId,
        initialNote: item.note,
      ),
    );
  }
}

class _CartNoteDialog extends ConsumerStatefulWidget {
  const _CartNoteDialog({
    required this.uid,
    required this.productId,
    required this.initialNote,
  });

  final String uid;
  final String productId;
  final String initialNote;

  @override
  ConsumerState<_CartNoteDialog> createState() => _CartNoteDialogState();
}

class _CartNoteDialogState extends ConsumerState<_CartNoteDialog> {
  late final TextEditingController _ctrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    return AlertDialog(
      title: Text(widget.initialNote.isEmpty ? strings.addNote : strings.editNote),
      content: TextField(
        controller: _ctrl,
        maxLength: 120,
        decoration: InputDecoration(hintText: strings.noteHint),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  setState(() => _saving = true);
                  await ref.read(basketRepositoryProvider).setNote(
                        uid: widget.uid,
                        productId: widget.productId,
                        note: _ctrl.text,
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
          child: Text(strings.saveLabel),
        ),
      ],
    );
  }
}

class _CheckoutBottomSheet extends ConsumerStatefulWidget {
  const _CheckoutBottomSheet({
    required this.outerContext,
    required this.customer,
    required this.items,
    required this.productsById,
    required this.shopsById,
  });

  final BuildContext outerContext;
  final AppUser customer;
  final List<BasketItem> items;
  final Map<String, Product> productsById;
  final Map<String, Shop> shopsById;

  @override
  ConsumerState<_CheckoutBottomSheet> createState() =>
      _CheckoutBottomSheetState();
}

class _CheckoutBottomSheetState extends ConsumerState<_CheckoutBottomSheet> {
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _upiRefCtrl;
  late final TextEditingController _proofCtrl;

  late String _selectedAreaId;
  PaymentMethod _paymentMethod = PaymentMethod.cod;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.customer.phone);
    _addressCtrl = TextEditingController();
    _noteCtrl = TextEditingController();
    _upiRefCtrl = TextEditingController();
    _proofCtrl = TextEditingController();
    final areas = ref.read(activeAreasProvider).value ?? const <MarketArea>[];
    _selectedAreaId = areas.any((a) => a.areaId == widget.customer.areaId)
        ? widget.customer.areaId
        : (areas.isNotEmpty ? areas.first.areaId : 'naurangia');
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _noteCtrl.dispose();
    _upiRefCtrl.dispose();
    _proofCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final settings = ref.watch(publicSettingsProvider).value;
    final controls = ref.watch(uiControlsProvider).valueOrNull ??
        UiControlsConfig.defaults();
    final shopIdsInCart = widget.items.map((e) => e.shopId).toSet();
    final involvedShops = [
      for (final sid in shopIdsInCart)
        if (widget.shopsById[sid] != null) widget.shopsById[sid]!,
    ];
    final selectedArea =
        areas.where((a) => a.areaId == _selectedAreaId).firstOrNull;
    final eta = selectedArea?.deliveryMinutes ??
        (settings?.defaultDeliveryMinutes ?? 45);
    final codEnabled = controls.customer.enableCod;
    final upiEnabled = controls.customer.enableUpi;
    final areaAllowsOrders = selectedArea?.ordersEnabled ?? true;
    final orderPlacementEnabled = areaAllowsOrders &&
        controls.isFeatureEnabled(
          'customer.order_placement',
          areaId: selectedArea?.areaId,
        );
    final effectiveMethod = _paymentMethod == PaymentMethod.cod && !codEnabled
        ? (upiEnabled ? PaymentMethod.upi : PaymentMethod.cod)
        : (_paymentMethod == PaymentMethod.upi && !upiEnabled
            ? (codEnabled ? PaymentMethod.cod : PaymentMethod.upi)
            : _paymentMethod);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.checkoutTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              shopIdsInCart.length > 1
                  ? '${shopIdsInCart.length} shop orders will be created cleanly for tracking • ETA ~$eta mins'
                  : 'Direct local delivery • ETA ~$eta mins',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            if (areas.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: areas.any((a) => a.areaId == _selectedAreaId)
                    ? _selectedAreaId
                    : areas.first.areaId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: '${strings.selectArea} *',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                ),
                items: areas
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.areaId,
                        child: Text(
                          '${a.localizedName(strings.languageCode)} (~${a.deliveryMinutes} min)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedAreaId = v);
                },
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: strings.isHindi
                    ? 'संपर्क मोबाइल नंबर *'
                    : 'Delivery Phone Number *',
                prefixIcon: const Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: strings.isHindi
                    ? 'डिलीवरी का पता / मोहल्ला / लैंडमार्क *'
                    : 'Full Delivery Address / Landmark *',
                prefixIcon: const Icon(Icons.home_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: strings.isHindi
                    ? 'डिलीवरी निर्देश (वैकल्पिक)'
                    : 'Delivery Note (Optional)',
                prefixIcon: const Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              strings.isHindi ? 'भुगतान का तरीका' : 'Payment Method',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (codEnabled)
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Cash on Delivery')),
                      selected: effectiveMethod == PaymentMethod.cod,
                      onSelected: (_) =>
                          setState(() => _paymentMethod = PaymentMethod.cod),
                    ),
                  ),
                if (codEnabled && upiEnabled) const SizedBox(width: 8),
                if (upiEnabled)
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('UPI QR / Ref')),
                      selected: effectiveMethod == PaymentMethod.upi,
                      onSelected: (_) =>
                          setState(() => _paymentMethod = PaymentMethod.upi),
                    ),
                  ),
              ],
            ),
            if (!codEnabled && !upiEnabled)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'All payment methods are temporarily disabled by Admin.',
                  style: TextStyle(color: AppColors.red, fontSize: 12.5),
                ),
              ),
            if (upiEnabled && effectiveMethod == PaymentMethod.upi) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Shop UPI Payment Details',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final s in involvedShops) ...[
                      Text(
                        '${s.name}: ${s.upiId.isNotEmpty ? s.upiId : "Pay on delivery or ask shop on WhatsApp"}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (s.upiQrUrl.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => showBazaarImagePreviewDialog(
                            context,
                            imageUrl: s.upiQrUrl,
                            title: '${s.name} UPI QR',
                          ),
                          child: Row(
                            children: [
                              BazaarImage(
                                imageUrl: s.upiQrUrl,
                                width: 72,
                                height: 72,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Tap QR to zoom & scan',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                    ],
                    TextField(
                      controller: _upiRefCtrl,
                      decoration: const InputDecoration(
                        labelText: 'UPI Transaction / UTR Reference (Optional)',
                        fillColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    BazaarImagePickerField(
                      slot: BazaarImageSlot.verificationDoc,
                      controller: _proofCtrl,
                      strings: strings,
                      enabled: !_placing,
                      onChanged: () => setState(() {}),
                    ),
                  ],
                ),
              ),
            ],
            if (!orderPlacementEnabled) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  controls.noticeFor(
                    'customer.order_placement',
                    areaId: selectedArea?.areaId,
                    fallback: 'Order placement is temporarily paused for this area.',
                  ),
                  style: const TextStyle(
                    color: AppColors.orangeDark,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: (_placing ||
                      !orderPlacementEnabled ||
                      (!codEnabled && !upiEnabled))
                  ? null
                  : () async {
                      if (_phoneCtrl.text.trim().length < 10 ||
                          _addressCtrl.text.trim().length < 4) {
                        if (widget.outerContext.mounted) {
                          ScaffoldMessenger.of(widget.outerContext).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Enter a valid delivery mobile number and full address.',
                              ),
                            ),
                          );
                        }
                        return;
                      }
                      final router = GoRouter.of(widget.outerContext);
                      final messenger =
                          ScaffoldMessenger.of(widget.outerContext);
                      setState(() => _placing = true);
                      try {
                        final createdOrderIds = await ref
                            .read(orderRepositoryProvider)
                            .placeOrdersFromCart(
                              customer: widget.customer,
                              cartItems: widget.items,
                              liveProductsById: widget.productsById,
                              liveShopsById: widget.shopsById,
                              deliveryAreaId:
                                  selectedArea?.areaId ?? _selectedAreaId,
                              deliveryAreaName:
                                  selectedArea?.nameEn ?? 'Naurangia',
                              deliveryAddress: _addressCtrl.text.trim(),
                              contactPhone: _phoneCtrl.text.trim(),
                              paymentMethod: effectiveMethod,
                              deliveryNote: _noteCtrl.text.trim(),
                              upiTransactionRef:
                                  effectiveMethod == PaymentMethod.upi
                                      ? _upiRefCtrl.text.trim()
                                      : '',
                              paymentProofUrl:
                                  effectiveMethod == PaymentMethod.upi
                                      ? _proofCtrl.text.trim()
                                      : '',
                              estimatedDeliveryMinutes: eta,
                            );
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Order placed successfully!'),
                          ),
                        );
                        if (createdOrderIds.length == 1) {
                          router.push('/orders/${createdOrderIds.first}');
                        } else {
                          router.go('/account');
                        }
                      } catch (e) {
                        if (mounted) setState(() => _placing = false);
                        messenger.showSnackBar(
                          SnackBar(content: Text('Could not place order: $e')),
                        );
                      }
                    },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: Text(_placing ? strings.loading : strings.placeOrder),
            ),
          ],
        ),
      ),
    );
  }
}
