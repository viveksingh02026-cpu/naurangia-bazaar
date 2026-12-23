import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';

class CustomerBasketScreen extends ConsumerStatefulWidget {
  const CustomerBasketScreen({super.key});

  @override
  ConsumerState<CustomerBasketScreen> createState() =>
      _CustomerBasketScreenState();
}

class _CustomerBasketScreenState extends ConsumerState<CustomerBasketScreen> {
  bool _groupByShop = true;

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final basketAsync = ref.watch(userBasketProvider);
    final products =
        ref.watch(publicProductsProvider).value ?? const <Product>[];
    final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];

    final productsById = {for (final p in products) p.productId: p};
    final shopsById = {for (final s in shops) s.shopId: s};

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: strings.home,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text(strings.basket),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(strings.isHindi ? 'English' : 'हिन्दी'),
          ),
        ],
      ),
      body: Center(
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
      ),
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
        icon: Icons.shopping_basket_outlined,
        title: strings.signInToSaveTitle,
        subtitle: strings.signInToSaveSubtitle,
        action: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/login?next=%2Fbasket'),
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

    if (!profile.isActive) {
      return AppEmptyState(
        icon: Icons.block_outlined,
        title: strings.errorGeneric,
        action: OutlinedButton(
          onPressed: () => context.go('/account-status'),
          child: Text(strings.accountLogin),
        ),
      );
    }

    return basketAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (err, _) => AppErrorState(
        message: strings.errorGeneric,
        retryLabel: strings.retry,
        onRetry: () => ref.invalidate(userBasketProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return AppEmptyState(
            icon: Icons.shopping_basket_outlined,
            title: strings.basketEmptyTitle,
            subtitle: strings.basketEmptySubtitle,
            action: FilledButton.icon(
              onPressed: () => context.go('/search'),
              icon: const Icon(Icons.storefront_outlined, size: 18),
              label: Text(strings.browseProducts),
            ),
          );
        }

        double totalEstimated = 0;
        var markedCount = 0;
        for (final item in items) {
          final live = productsById[item.productId];
          final unitPrice = live?.price ?? item.savedPrice;
          totalEstimated += unitPrice * item.quantityCount;
          if (item.isChecked) markedCount++;
        }
        final remainingCount = items.length - markedCount;

        // Group items by shopId cleanly for Shop-Wise view.
        final groupedByShop = <String, List<BasketItem>>{};
        for (final item in items) {
          groupedByShop
              .putIfAbsent(item.shopId, () => <BasketItem>[])
              .add(item);
        }

        // Unmarked items first in Checklist view.
        final checklistItems = List<BasketItem>.from(items)
          ..sort((a, b) {
            if (a.isChecked != b.isChecked) {
              return a.isChecked ? 1 : -1;
            }
            return 0;
          });

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.shopping_basket_rounded,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.estimatedTotal,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                              Text(
                                AppFormatters.formatPrice(totalEstimated),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryDark,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${strings.markedDone}: $markedCount/${items.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: AppColors.inStock,
                              ),
                            ),
                            Text(
                              '${strings.remainingItems}: $remainingCount',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 6,
                        value: items.isEmpty ? 0 : markedCount / items.length,
                        backgroundColor: AppColors.surfaceMuted,
                        color: AppColors.inStock,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment<bool>(
                              value: true,
                              icon: const Icon(Icons.storefront_outlined, size: 17),
                              label: Text(strings.shopWise),
                            ),
                            ButtonSegment<bool>(
                              value: false,
                              icon: const Icon(Icons.checklist_rounded, size: 17),
                              label: Text(strings.allItemsChecklist),
                            ),
                          ],
                          selected: <bool>{_groupByShop},
                          onSelectionChanged: (selection) {
                            setState(() => _groupByShop = selection.first);
                          },
                        ),
                        if (markedCount > 0)
                          OutlinedButton.icon(
                            onPressed: () {
                              final checkedIds = items
                                  .where((i) => i.isChecked)
                                  .map((i) => i.productId)
                                  .toList();
                              ref.read(basketRepositoryProvider).clearItems(
                                    uid: profile.uid,
                                    productIds: checkedIds,
                                  );
                            },
                            icon: const Icon(Icons.done_all_rounded, size: 17),
                            label: Text('${strings.clearMarked} ($markedCount)'),
                          ),
                        TextButton.icon(
                          onPressed: () => _confirmClearBasket(
                            context,
                            uid: profile.uid,
                            productIds:
                                items.map((i) => i.productId).toList(),
                            strings: strings,
                          ),
                          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                          label: Text(strings.clearBasket),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_groupByShop)
              ...groupedByShop.entries.map((entry) {
                final shopId = entry.key;
                final shopItems = entry.value;
                final shop = shopsById[shopId];
                final shopName = shop != null
                    ? shop.localizedName(strings.languageCode)
                    : shopItems.first.localizedShopName(strings.languageCode);
                final shopSubtotal = shopItems.fold<double>(
                  0,
                  (sum, i) =>
                      sum +
                      ((productsById[i.productId]?.price ?? i.savedPrice) *
                          i.quantityCount),
                );
                final waNumber = shop == null
                    ? ''
                    : (shop.whatsapp.trim().isNotEmpty
                        ? shop.whatsapp
                        : shop.phone);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: shop == null
                                    ? null
                                    : () => context.go('/shops/$shopId'),
                                child: BazaarImage(
                                  imageUrl: shop?.imageUrl ?? '',
                                  width: 44,
                                  height: 44,
                                  fallbackIcon: Icons.storefront_rounded,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InkWell(
                                  onTap: shop == null
                                      ? null
                                      : () => context.go('/shops/$shopId'),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        shopName.isEmpty
                                            ? strings.shops
                                            : shopName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        '${shopItems.length} • ${AppFormatters.formatPrice(shopSubtotal)}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: AppColors.textSecondary,
                                                fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (shop != null)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    shop.isOpen
                                        ? strings.openNow
                                        : strings.closedNow,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                          if (shop != null) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      ContactLauncher.callPhone(shop.phone),
                                  icon:
                                      const Icon(Icons.call_rounded, size: 17),
                                  label: Text(strings.callShop),
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.whatsapp,
                                  ),
                                  onPressed: () {
                                    final inquiry = _buildShopWhatsAppList(
                                      shop: shop,
                                      items: shopItems,
                                      productsById: productsById,
                                    );
                                    ContactLauncher.openWhatsApp(
                                      waNumber,
                                      message: inquiry,
                                    );
                                  },
                                  icon:
                                      const Icon(Icons.chat_rounded, size: 17),
                                  label: Text(strings.whatsappShopList),
                                ),
                              ],
                            ),
                          ],
                          const Divider(height: 22),
                          ...shopItems.map(
                            (item) => _BasketItemTile(
                              uid: profile.uid,
                              item: item,
                              liveProduct: productsById[item.productId],
                              shopName: shopName,
                              strings: strings,
                              showShopSubtitle: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              })
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: checklistItems.map((item) {
                      final shop = shopsById[item.shopId];
                      final shopName = shop != null
                          ? shop.localizedName(strings.languageCode)
                          : item.localizedShopName(strings.languageCode);
                      return _BasketItemTile(
                        uid: profile.uid,
                        item: item,
                        liveProduct: productsById[item.productId],
                        shopName: shopName,
                        strings: strings,
                        showShopSubtitle: true,
                      );
                    }).toList(),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                strings.basketDisclaimer,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    );
  }

  String _buildShopWhatsAppList({
    required Shop shop,
    required List<BasketItem> items,
    required Map<String, Product> productsById,
  }) {
    final activeItems = items.where((i) => !i.isChecked).toList();
    final targetItems = activeItems.isNotEmpty ? activeItems : items;
    final buffer = StringBuffer(
      'Namaste ${shop.name}, please confirm availability for my Naurangia Bazaar list:\n',
    );
    double total = 0;
    for (final item in targetItems) {
      final live = productsById[item.productId];
      final price = live?.price ?? item.savedPrice;
      final lineTotal = price * item.quantityCount;
      total += lineTotal;
      final title =
          '${item.brand} ${live?.name ?? item.productName}'.trim();
      final pack = live?.formattedPack ?? item.unitLabel;
      buffer.write(
        '• $title ($pack) × ${item.quantityCount} (~${AppFormatters.formatPrice(lineTotal)})',
      );
      if (item.note.trim().isNotEmpty) {
        buffer.write(' [${item.note.trim()}]');
      }
      buffer.writeln();
    }
    buffer.write(
      'Estimated Total: ${AppFormatters.formatPrice(total)}\nThank you!',
    );
    return buffer.toString();
  }

  Future<void> _confirmClearBasket(
    BuildContext context, {
    required String uid,
    required List<String> productIds,
    required AppStrings strings,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(strings.clearBasket),
        content: Text(
          strings.isHindi
              ? 'क्या आप अपनी टोकरी के सभी ${productIds.length} सामान हटाना चाहते हैं?'
              : 'Remove all ${productIds.length} saved items from your basket?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(strings.clearBasket),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(basketRepositoryProvider).clearItems(
            uid: uid,
            productIds: productIds,
          );
    }
  }
}

class _BasketItemTile extends ConsumerWidget {
  const _BasketItemTile({
    required this.uid,
    required this.item,
    required this.liveProduct,
    required this.shopName,
    required this.strings,
    required this.showShopSubtitle,
  });

  final String uid;
  final BasketItem item;
  final Product? liveProduct;
  final String shopName;
  final AppStrings strings;
  final bool showShopSubtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productName = liveProduct != null
        ? liveProduct!.localizedName(strings.languageCode)
        : item.localizedProductName(strings.languageCode);
    final brand = liveProduct?.brand ?? item.brand;
    final pack = liveProduct?.formattedPack ?? item.unitLabel;
    final unitPrice = liveProduct?.price ?? item.savedPrice;
    final lineTotal = unitPrice * item.quantityCount;
    final priceChanged =
        liveProduct != null && liveProduct!.price != item.savedPrice;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: item.isChecked ? 0.65 : 1.0,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: item.isChecked
                ? AppColors.surfaceMuted
                : AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: item.isChecked,
                    onChanged: (checked) {
                      ref.read(basketRepositoryProvider).toggleChecked(
                            uid: uid,
                            productId: item.productId,
                            isChecked: checked ?? !item.isChecked,
                          );
                    },
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: liveProduct == null
                        ? null
                        : () => context.go('/products/${item.productId}'),
                    child: BazaarImage(
                      imageUrl: liveProduct?.imageUrl ?? '',
                      width: 56,
                      height: 56,
                      fallbackIcon: Icons.shopping_bag_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: liveProduct == null
                          ? null
                          : () => context.go('/products/${item.productId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$brand $productName'.trim(),
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  decoration: item.isChecked
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                          Text(
                            showShopSubtitle && shopName.isNotEmpty
                                ? '$pack • $shopName'
                                : pack,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${AppFormatters.formatPrice(unitPrice)} × ${item.quantityCount} = ${AppFormatters.formatPrice(lineTotal)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark,
                                  fontSize: 13,
                                ),
                              ),
                              if (liveProduct != null)
                                StockBadge(
                                  status: liveProduct!.stockStatus,
                                  strings: strings,
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.outOfStockBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    strings.itemUnavailable,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.outOfStock,
                                    ),
                                  ),
                                ),
                              if (priceChanged)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondarySoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    strings.priceUpdatedSinceSaved,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (item.note.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.note.trim(),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () =>
                              ref.read(basketRepositoryProvider).setQuantity(
                                    uid: uid,
                                    productId: item.productId,
                                    quantityCount: item.quantityCount - 1,
                                  ),
                          icon: const Icon(Icons.remove_rounded, size: 17),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            '${item.quantityCount}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () =>
                              ref.read(basketRepositoryProvider).setQuantity(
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
                    onPressed: () => _editNoteDialog(context, ref),
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: Text(
                      item.note.trim().isEmpty
                          ? strings.addNote
                          : strings.editNote,
                    ),
                  ),
                  IconButton(
                    tooltip: strings.removeFromBasket,
                    onPressed: () =>
                        ref.read(basketRepositoryProvider).removeItem(
                              uid: uid,
                              productId: item.productId,
                            ),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.outOfStock,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editNoteDialog(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _NoteEditorDialog(
        initialNote: item.note,
        strings: strings,
      ),
    );
    if (result != null) {
      await ref.read(basketRepositoryProvider).setNote(
            uid: uid,
            productId: item.productId,
            note: result,
          );
    }
  }
}

class _NoteEditorDialog extends StatefulWidget {
  const _NoteEditorDialog({
    required this.initialNote,
    required this.strings,
  });

  final String initialNote;
  final AppStrings strings;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController _ctrl;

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
    return AlertDialog(
      title: Text(
        widget.initialNote.trim().isEmpty
            ? widget.strings.addNote
            : widget.strings.editNote,
      ),
      content: TextField(
        controller: _ctrl,
        maxLength: 120,
        decoration: InputDecoration(hintText: widget.strings.noteHint),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(widget.strings.saveLabel),
        ),
      ],
    );
  }
}
