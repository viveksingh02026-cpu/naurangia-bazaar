import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

/// Prompts signed-out shoppers to log in or register before saving to their basket.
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
                      Icons.shopping_basket_rounded,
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
  final profile = ref.read(currentUserProfileProvider).value;
  if (profile == null) {
    await showSignInForBasketSheet(
      context,
      strings: strings,
    );
    return;
  }
  if (!profile.isActive) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.errorGeneric)),
    );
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
          duration: const Duration(seconds: 2),
          content: Text(strings.basketAdded),
          action: SnackBarAction(
            label: strings.viewBasket,
            onPressed: () => context.go('/basket'),
          ),
        ),
      );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${strings.errorGeneric} ($e)')),
    );
  }
}

class BasketAppBarButton extends ConsumerWidget {
  const BasketAppBarButton({
    super.key,
    required this.strings,
  });

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(basketItemCountProvider);
    return IconButton(
      tooltip: strings.basket,
      onPressed: () => context.go('/basket'),
      icon: Badge.count(
        count: count,
        isLabelVisible: count > 0,
        child: const Icon(Icons.shopping_basket_outlined),
      ),
    );
  }
}

/// Interactive save / mark / quantity stepper control for any product card or offer row.
class BasketSaveControl extends ConsumerWidget {
  const BasketSaveControl({
    super.key,
    required this.product,
    required this.shop,
    required this.strings,
    this.compact = false,
  });

  final Product product;
  final Shop? shop;
  final AppStrings strings;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final basketMap = ref.watch(basketByProductIdProvider);
    final savedItem = basketMap[product.productId];

    if (profile == null || !profile.isActive || savedItem == null) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          visualDensity:
              compact ? VisualDensity.compact : VisualDensity.standard,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 6 : 8,
          ),
        ),
        onPressed: () => addProductToUserBasket(
          context: context,
          ref: ref,
          product: product,
          shop: shop,
          strings: strings,
        ),
        icon: Icon(
          Icons.add_shopping_cart_rounded,
          size: compact ? 16 : 18,
        ),
        label: Text(compact ? strings.saveShort : strings.saveToBasket),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: savedItem.isChecked
            ? AppColors.inStockBg
            : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: savedItem.isChecked
              ? AppColors.inStock.withValues(alpha: 0.4)
              : AppColors.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: savedItem.isChecked
                ? strings.remainingItems
                : strings.markedDone,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: () => ref.read(basketRepositoryProvider).toggleChecked(
                  uid: profile.uid,
                  productId: product.productId,
                  isChecked: !savedItem.isChecked,
                ),
            icon: Icon(
              savedItem.isChecked
                  ? Icons.check_circle_rounded
                  : Icons.shopping_basket_rounded,
              size: 17,
              color:
                  savedItem.isChecked ? AppColors.inStock : AppColors.primary,
            ),
          ),
          IconButton(
            tooltip: savedItem.quantityCount <= 1
                ? strings.removeFromBasket
                : '-',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: () => ref.read(basketRepositoryProvider).setQuantity(
                  uid: profile.uid,
                  productId: product.productId,
                  quantityCount: savedItem.quantityCount - 1,
                ),
            icon: Icon(
              savedItem.quantityCount <= 1
                  ? Icons.delete_outline_rounded
                  : Icons.remove_rounded,
              size: 16,
              color: AppColors.textPrimary,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '${savedItem.quantityCount}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          IconButton(
            tooltip: '+',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: () => ref.read(basketRepositoryProvider).setQuantity(
                  uid: profile.uid,
                  productId: product.productId,
                  quantityCount: savedItem.quantityCount + 1,
                ),
            icon: const Icon(
              Icons.add_rounded,
              size: 16,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
