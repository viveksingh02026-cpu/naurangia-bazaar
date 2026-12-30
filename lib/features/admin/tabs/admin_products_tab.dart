import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';
import 'package:naurangia_bazaar/features/seller/seller_product_form_dialog.dart';

class AdminProductsTab extends ConsumerStatefulWidget {
  const AdminProductsTab({super.key});

  @override
  ConsumerState<AdminProductsTab> createState() => _AdminProductsTabState();
}

class _AdminProductsTabState extends ConsumerState<AdminProductsTab> {
  String _search = '';
  ProductApprovalStatus? _approvalFilter;

  Future<void> _openCorrectionOrRejectDialog(
    BuildContext context,
    String adminUid,
    Product product,
    ProductApprovalStatus status,
  ) async {
    final noteCtrl = TextEditingController(text: product.approvalNote);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          status == ProductApprovalStatus.rejected
              ? 'Reject ${product.name}'
              : 'Request Corrections — ${product.name}',
        ),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Feedback note for Seller *',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: status == ProductApprovalStatus.rejected
                  ? AppColors.red
                  : AppColors.blue,
            ),
            onPressed: () async {
              await ref.read(productRepositoryProvider).reviewProductApproval(
                    adminUid: adminUid,
                    product: product,
                    status: status,
                    note: noteCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: Text(
              status == ProductApprovalStatus.rejected
                  ? 'Reject Product'
                  : 'Send Correction Request',
            ),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final productsAsync = ref.watch(adminProductsProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final categories =
        ref.watch(adminCategoriesProvider).value ?? const <MarketCategory>[];
    final shopsById = {for (final s in shops) s.shopId: s};
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Product Approvals & Moderation',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  SizedBox(
                    width: 280,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search product, brand, or shop...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) =>
                          setState(() => _search = v.trim().toLowerCase()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All Products'),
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
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load products: $e',
              onRetry: () => ref.invalidate(adminProductsProvider),
            ),
            data: (products) {
              final filtered = products.where((p) {
                if (_approvalFilter != null &&
                    p.approvalStatus != _approvalFilter) {
                  return false;
                }
                if (_search.isEmpty) return true;
                final shopName = shopsById[p.shopId]?.name ?? '';
                return '${p.name} ${p.nameHi} ${p.brand} $shopName'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No products match filter',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final p = filtered[index];
                  final shopName = shopsById[p.shopId]?.name ?? p.shopId;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              BazaarImage(
                                imageUrl: p.imageUrl,
                                width: 54,
                                height: 54,
                                borderRadius: 12,
                                fallbackIcon: Icons.inventory_2_outlined,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${p.brand} ${p.name} (${p.formattedPack})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '$shopName • ${AppFormatters.formatPrice(p.price)}${p.hasDiscount ? " (MRP ${AppFormatters.formatPrice(p.effectiveMrp)})" : ""} • ${p.availableStockCount} units',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Chip(
                                label: Text(
                                  strings.approvalLabel(p.approvalStatus),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                          if (p.approvalNote.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Review Note: ${p.approvalNote}',
                              style: const TextStyle(
                                color: AppColors.red,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (p.approvalStatus !=
                                  ProductApprovalStatus.approved)
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.secondaryDark,
                                  ),
                                  onPressed: () => ref
                                      .read(productRepositoryProvider)
                                      .reviewProductApproval(
                                        adminUid: adminUid,
                                        product: p,
                                        status: ProductApprovalStatus.approved,
                                      ),
                                  icon: const Icon(Icons.check_rounded, size: 17),
                                  label: const Text('Approve'),
                                ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _openCorrectionOrRejectDialog(
                                  context,
                                  adminUid,
                                  p,
                                  ProductApprovalStatus.changesRequested,
                                ),
                                icon: const Icon(Icons.edit_note_rounded, size: 17),
                                label: const Text('Request Fix'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _openCorrectionOrRejectDialog(
                                  context,
                                  adminUid,
                                  p,
                                  ProductApprovalStatus.rejected,
                                ),
                                icon: const Icon(
                                  Icons.block_rounded,
                                  size: 17,
                                  color: AppColors.red,
                                ),
                                label: const Text(
                                  'Reject',
                                  style: TextStyle(color: AppColors.red),
                                ),
                              ),
                              FilterChip(
                                label: const Text('Featured'),
                                selected: p.isFeatured,
                                onSelected: (v) => ref
                                    .read(productRepositoryProvider)
                                    .reviewProductApproval(
                                      adminUid: adminUid,
                                      product: p,
                                      status: p.approvalStatus,
                                      note: p.approvalNote,
                                      isFeatured: v,
                                    ),
                              ),
                              IconButton(
                                tooltip: 'Edit Details',
                                onPressed: () => showSellerProductFormDialog(
                                  context: context,
                                  ref: ref,
                                  sellerUid: adminUid,
                                  shopId: p.shopId,
                                  categories: categories,
                                  existing: p,
                                  actorRole: UserRole.admin,
                                ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Delete Product',
                                onPressed: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Delete Product?'),
                                      content: Text(
                                        'Permanently delete "${p.name}" from Firestore?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(ctx).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: AppColors.red,
                                          ),
                                          onPressed: () =>
                                              Navigator.of(ctx).pop(true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true) return;
                                  try {
                                    await ref
                                        .read(productRepositoryProvider)
                                        .deleteProduct(
                                          actorUid: adminUid,
                                          actorRole: UserRole.admin,
                                          product: p,
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Deleted "${p.name}".',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          backgroundColor: AppColors.red,
                                          content: Text('Delete failed: $e'),
                                        ),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.red,
                                ),
                              ),
                            ],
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
