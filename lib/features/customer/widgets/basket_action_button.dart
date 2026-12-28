import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

/// Prompts signed-out shoppers to log in or register before adding items to Cart.
Future<void> showSignInForBasketSheet(
  BuildContext context, {
  required AppStrings strings,
  String? nextPath,
}) async {
  final targetNext = (nextPath != null && nextPath.startsWith('/'))
      ? nextPath
      : GoRouterState.of(context).uri.toString();

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.shopping_cart_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      strings.signInToSaveTitle,
                      style: Theme.of(sheetCtx)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                strings.signInToSaveSubtitle,
                style: Theme.of(sheetCtx)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: Text(strings.cancel),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      context.go(
                        '/login?next=${Uri.encodeQueryComponent(targetNext)}',
                      );
                    },
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: Text(strings.loginOrRegister),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> addProductToUserBasket({
  required BuildContext context,
  required WidgetRef ref,
  required Product product,
  required Shop? shop,
  required AppStrings strings,
  int quantityDelta = 1,
}) async {
  final authUser = ref.read(firebaseAuthStateProvider).value;
  final profile = ref.read(currentUserProfileProvider).value;

  if (profile == null || !profile.isActive) {
    if (authUser != null && profile == null) {
      context.go('/account-status');
      return;
    }
    await showSignInForBasketSheet(context, strings: strings);
    return;
  }

  try {
    await ref.read(basketRepositoryProvider).addOrIncrementItem(
          uid: profile.uid,
          product: product,
          shop: shop,
          quantityDelta: quantityDelta,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings.basketAdded),
          action: SnackBarAction(
            label: strings.viewBasket,
            onPressed: () => context.go('/cart'),
          ),
        ),
      );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${strings.errorGeneric} $e')),
    );
  }
}

/// Top AppBar Cart button with live red item count badge.
class BasketAppBarButton extends ConsumerWidget {
  const BasketAppBarButton({super.key, required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(enableOrdersProvider)) {
      return const SizedBox.shrink();
    }
    final itemCount = ref.watch(basketItemCountProvider);
    return IconButton(
      tooltip: strings.cart,
      onPressed: () => context.go('/cart'),
      icon: Badge.count(
        count: itemCount,
        isLabelVisible: itemCount > 0,
        backgroundColor: AppColors.red,
        child: const Icon(Icons.shopping_cart_outlined),
      ),
    );
  }
}

/// Reusable Cart "Add +" / inline quantity stepper button on product cards & detail screens.
class BasketActionButton extends ConsumerStatefulWidget {
  const BasketActionButton({
    super.key,
    required this.product,
    required this.shop,
    required this.strings,
    this.compact = false,
    this.fullWidth = false,
  });

  final Product product;
  final Shop? shop;
  final AppStrings strings;
  final bool compact;
  final bool fullWidth;

  @override
  ConsumerState<BasketActionButton> createState() => _BasketActionButtonState();
}

class _BasketActionButtonState extends ConsumerState<BasketActionButton> {
  bool _busy = false;

  Future<void> _setQuantity(String uid, int nextQty) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(basketRepositoryProvider).setQuantity(
            uid: uid,
            productId: widget.product.productId,
            quantityCount: nextQty,
          );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(enableOrdersProvider)) {
      return const SizedBox.shrink();
    }
    final profile = ref.watch(currentUserProfileProvider).value;
    final basketMap = ref.watch(basketByProductIdProvider);
    final existing = basketMap[widget.product.productId];
    final outOfStock = widget.product.stockStatus == StockStatus.outOfStock;

    if (existing != null && profile != null) {
      return Container(
        height: widget.compact ? 32 : 40,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize:
              widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              tooltip: 'Decrease',
              icon: Icon(
                existing.quantityCount <= 1
                    ? Icons.delete_outline_rounded
                    : Icons.remove_rounded,
                size: 16,
                color: Colors.white,
              ),
              onPressed: _busy
                  ? null
                  : () => _setQuantity(profile.uid, existing.quantityCount - 1),
            ),
            Text(
              '${existing.quantityCount}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            IconButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              tooltip: 'Increase',
              icon: const Icon(
                Icons.add_rounded,
                size: 16,
                color: Colors.white,
              ),
              onPressed: _busy
                  ? null
                  : () => _setQuantity(profile.uid, existing.quantityCount + 1),
            ),
          ],
        ),
      );
    }

    final btn = SizedBox(
      height: widget.compact ? 32 : 42,
      width: widget.fullWidth ? double.infinity : null,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: outOfStock ? AppColors.textSecondary : AppColors.primary,
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 12 : 16),
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        onPressed: _busy || outOfStock
            ? null
            : () async {
                setState(() => _busy = true);
                try {
                  await addProductToUserBasket(
                    context: context,
                    ref: ref,
                    product: widget.product,
                    shop: widget.shop,
                    strings: widget.strings,
                  );
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
        child: Text(
          outOfStock
              ? (widget.strings.isHindi ? 'उपलब्ध नहीं' : 'Out')
              : (widget.compact
                  ? widget.strings.addButton
                  : widget.strings.saveToBasket),
          style: TextStyle(
            fontSize: widget.compact ? 12 : 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
    return btn;
  }
}
