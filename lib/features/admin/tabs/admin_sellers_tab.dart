import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminSellersTab extends ConsumerStatefulWidget {
  const AdminSellersTab({super.key});

  @override
  ConsumerState<AdminSellersTab> createState() => _AdminSellersTabState();
}

class _AdminSellersTabState extends ConsumerState<AdminSellersTab> {
  String _filter = 'all'; // 'all', 'pending', 'approved', 'suspended'

  Future<void> _openShopFormDialog(
    BuildContext context, {
    required String adminUid,
    Shop? existing,
  }) async {
    final strings = ref.read(appStringsProvider);
    final areas = ref.read(adminAreasProvider).value ?? const <MarketArea>[];
    final activeAreas = areas.isNotEmpty
        ? areas
        : (ref.read(activeAreasProvider).value ?? const <MarketArea>[]);
    final categories =
        ref.read(adminCategoriesProvider).value ?? const <MarketCategory>[];

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final nameHiCtrl = TextEditingController(text: existing?.nameHi ?? '');
    final ownerCtrl = TextEditingController(text: existing?.ownerName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final waCtrl = TextEditingController(text: existing?.whatsapp ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final landmarkCtrl = TextEditingController(text: existing?.landmark ?? '');
    final hoursCtrl = TextEditingController(
      text: existing?.openingHours ?? '08:00 AM - 09:00 PM',
    );
    final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final posterCtrl = TextEditingController(text: existing?.posterUrl ?? '');

    var selectedAreaId = existing?.areaId ??
        (activeAreas.isNotEmpty ? activeAreas.first.areaId : 'naurangia');
    var selectedCategoryId = existing?.categoryId ??
        (categories.isNotEmpty ? categories.first.categoryId : 'cat-grocery');
    var isApproved = existing?.isApproved ?? true;
    var isActive = existing?.isActive ?? true;
    var isOpen = existing?.isOpen ?? true;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Create Shop' : 'Edit Shop Details'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Shop Name *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameHiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Shop Name (Hindi)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ownerCtrl,
                    decoration: const InputDecoration(labelText: 'Owner Name *'),
                  ),
                  const SizedBox(height: 10),
                  if (activeAreas.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: activeAreas.any(
                              (a) => a.areaId == selectedAreaId)
                          ? selectedAreaId
                          : activeAreas.first.areaId,
                      decoration: const InputDecoration(labelText: 'Area *'),
                      items: activeAreas
                          .map(
                            (a) => DropdownMenuItem(
                              value: a.areaId,
                              child: Text(a.nameEn),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedAreaId = v);
                      },
                    ),
                  const SizedBox(height: 10),
                  if (categories.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: categories.any(
                              (c) => c.categoryId == selectedCategoryId)
                          ? selectedCategoryId
                          : categories.first.categoryId,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.categoryId,
                              child: Text(c.nameEn),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() => selectedCategoryId = v);
                        }
                      },
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Phone *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: waCtrl,
                    decoration: const InputDecoration(labelText: 'WhatsApp'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(labelText: 'Address *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: landmarkCtrl,
                    decoration: const InputDecoration(labelText: 'Landmark'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: hoursCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Opening Hours',
                    ),
                  ),
                  const SizedBox(height: 12),
                  BazaarImagePickerField(
                    slot: BazaarImageSlot.shopLogo,
                    controller: imageCtrl,
                    strings: strings,
                    enabled: !saving,
                    onChanged: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  BazaarImagePickerField(
                    slot: BazaarImageSlot.shopPoster,
                    controller: posterCtrl,
                    strings: strings,
                    enabled: !saving,
                    onChanged: () => setDialogState(() {}),
                  ),
                  SwitchListTile(
                    title: const Text('Approved & Verified'),
                    value: isApproved,
                    onChanged: (v) => setDialogState(() => isApproved = v),
                  ),
                  SwitchListTile(
                    title: const Text('Active in Marketplace'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty ||
                          ownerCtrl.text.trim().isEmpty) {
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        final area = activeAreas
                            .where((a) => a.areaId == selectedAreaId)
                            .firstOrNull;
                        final cat = categories
                            .where((c) => c.categoryId == selectedCategoryId)
                            .firstOrNull;
                        final shopRepo = ref.read(shopRepositoryProvider);
                        final shopObj = Shop(
                          shopId: existing?.shopId ?? '',
                          name: nameCtrl.text.trim(),
                          nameHi: nameHiCtrl.text.trim(),
                          ownerName: ownerCtrl.text.trim(),
                          phone: phoneCtrl.text.trim(),
                          whatsapp: waCtrl.text.trim(),
                          address: addressCtrl.text.trim(),
                          landmark: landmarkCtrl.text.trim(),
                          openingHours: hoursCtrl.text.trim(),
                          imageUrl: imageCtrl.text.trim(),
                          posterUrl: posterCtrl.text.trim(),
                          isOpen: isOpen,
                          isApproved: isApproved,
                          isActive: isActive,
                          sellerUid: existing?.sellerUid,
                          areaId: area?.areaId ?? selectedAreaId,
                          areaName: area?.nameEn ?? 'Naurangia',
                          categoryId: cat?.categoryId ?? selectedCategoryId,
                          categoryName: cat?.nameEn ?? 'Grocery',
                          verificationStatus: isApproved
                              ? (isActive
                                  ? VerificationStatus.approved
                                  : VerificationStatus.suspended)
                              : VerificationStatus.pending,
                          upiId: existing?.upiId ?? '',
                          upiQrUrl: existing?.upiQrUrl ?? '',
                          ratingAvg: existing?.ratingAvg ?? 0,
                          ratingCount: existing?.ratingCount ?? 0,
                        );
                        if (existing == null) {
                          await shopRepo.createShop(
                            adminUid: adminUid,
                            shop: shopObj,
                          );
                        } else {
                          await shopRepo.updateShopByAdmin(
                            adminUid: adminUid,
                            shop: shopObj,
                            action: 'shop_edit',
                            summary: 'Updated shop ${shopObj.name}',
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Shop'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    nameHiCtrl.dispose();
    ownerCtrl.dispose();
    phoneCtrl.dispose();
    waCtrl.dispose();
    addressCtrl.dispose();
    landmarkCtrl.dispose();
    hoursCtrl.dispose();
    imageCtrl.dispose();
    posterCtrl.dispose();
  }

  Future<void> _openCreateSellerDialog(
    BuildContext context, {
    required String adminUid,
    required List<Shop> shops,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    var selectedShopId = shops.first.shopId;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final maxDialogHeight = MediaQuery.sizeOf(ctx).height * 0.82;
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: maxDialogHeight,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 20, 24, 12),
                    child: Text(
                      'Create Seller Account',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: selectedShopId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Assign Shop *',
                              ),
                              items: shops
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s.shopId,
                                      child: Text(
                                        s.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setDialogState(() => selectedShopId = v);
                                }
                              },
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: nameCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Shopkeeper Name *',
                              ),
                              validator: (v) =>
                                  (v?.trim().isEmpty ?? true) ? 'Required' : null,
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: phoneCtrl,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Phone *',
                              ),
                              validator: (v) =>
                                  (v?.trim().isEmpty ?? true) ? 'Required' : null,
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Login Email or 10-digit Mobile *',
                              ),
                              validator: (v) =>
                                  (v?.trim().isEmpty ?? true) ? 'Required' : null,
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: passCtrl,
                              obscureText: true,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                labelText: 'Temporary Password (min 6 chars) *',
                              ),
                              validator: (v) => (v == null || v.length < 6)
                                  ? 'Min 6 characters'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(dialogCtx).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(formKey.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  setDialogState(() => saving = true);
                                  try {
                                    await ref
                                        .read(authRepositoryProvider)
                                        .createSellerAccount(
                                          adminUid: adminUid,
                                          email: emailCtrl.text.trim(),
                                          password: passCtrl.text,
                                          displayName: nameCtrl.text.trim(),
                                          phone: phoneCtrl.text.trim(),
                                          shopId: selectedShopId,
                                        );
                                    if (dialogCtx.mounted) {
                                      Navigator.of(dialogCtx).pop();
                                    }
                                  } on AuthActionException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text(e.message)),
                                      );
                                    }
                                  } finally {
                                    if (ctx.mounted) {
                                      setDialogState(() => saving = false);
                                    }
                                  }
                                },
                          child: Text(saving ? 'Creating...' : 'Create Seller'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _openRejectDialog(
    BuildContext context,
    String adminUid,
    Shop shop,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _RejectShopDialog(
        shopName: shop.name,
        onReject: (reason) =>
            ref.read(shopRepositoryProvider).setShopApprovalAndActive(
                  adminUid: adminUid,
                  shop: shop,
                  isApproved: false,
                  isActive: false,
                  verificationStatus: VerificationStatus.rejected,
                  rejectionReason: reason,
                ),
      ),
    );
  }

  void _showShopOrdersAndProductsSheet(
    BuildContext context,
    Shop shop,
    List<Product> products,
    List<BazaarOrder> orders,
  ) {
    final shopProducts =
        products.where((p) => p.shopId == shop.shopId).toList();
    final shopOrders = orders.where((o) => o.shopId == shop.shopId).toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final verification =
              sheetRef.watch(shopVerificationProvider(shop.shopId)).value;
          final docs = (verification?.verificationDocs.isNotEmpty ?? false)
              ? verification!.verificationDocs
              : shop.verificationDocs;
          final rejectionNote =
              (verification?.rejectionReason.isNotEmpty ?? false)
                  ? verification!.rejectionReason
                  : shop.rejectionReason;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.7,
            builder: (ctx, ctrl) => ListView(
              controller: ctrl,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  '${shop.name} — Inspection',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (rejectionNote.trim().isNotEmpty) ...[
                  Text(
                    'Verification Note: ${rejectionNote.trim()}',
                    style: const TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (docs.isNotEmpty) ...[
                  const Text(
                    'Uploaded Verification Documents:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (int i = 0; i < docs.length; i++)
                        InkWell(
                          onTap: () => showBazaarImagePreviewDialog(
                            ctx,
                            imageUrl: docs[i],
                            title: '${shop.name} — Document ${i + 1}',
                          ),
                          child: BazaarImage(
                            imageUrl: docs[i],
                            width: 110,
                            height: 82,
                          ),
                        ),
                    ],
                  ),
                  const Divider(height: 22),
                ],
            Text(
              'Products (${shopProducts.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            for (final p in shopProducts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${p.brand} ${p.name}'),
                subtitle: Text(
                  '${AppFormatters.formatPrice(p.price)} • ${p.approvalStatus.value}',
                ),
              ),
            const Divider(height: 20),
            Text(
              'Orders (${shopOrders.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            for (final o in shopOrders)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${o.customerName} • ${AppFormatters.formatPrice(o.totalAmount)}'),
                subtitle: Text(o.status.value.toUpperCase()),
              ),
            ],
          ),
        );
      },
    ),
  );
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(adminShopsProvider);
    final users = ref.watch(adminUsersProvider).value ?? const <AppUser>[];
    final products =
        ref.watch(adminProductsProvider).value ?? const <Product>[];
    final orders = ref.watch(adminOrdersProvider).value ?? const <BazaarOrder>[];
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final usersByUid = {for (final u in users) u.uid: u};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Manage Sellers & Shops Verification',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            _openShopFormDialog(context, adminUid: adminUid),
                        icon: const Icon(Icons.add_business_rounded),
                        label: const Text('Add Shop'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: (shopsAsync.value ?? const <Shop>[]).isEmpty
                            ? null
                            : () => _openCreateSellerDialog(
                                  context,
                                  adminUid: adminUid,
                                  shops: shopsAsync.value ?? const <Shop>[],
                                ),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Create Seller'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in [
                    ('all', 'All Shops'),
                    ('pending', 'Pending Verification'),
                    ('approved', 'Verified & Active'),
                    ('suspended', 'Rejected / Suspended'),
                  ])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: _filter == item.$1,
                      onSelected: (_) => setState(() => _filter = item.$1),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: shopsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (shops) {
              final filtered = shops.where((s) {
                switch (_filter) {
                  case 'pending':
                    return !s.isApproved &&
                        s.effectiveVerificationStatus !=
                            VerificationStatus.rejected;
                  case 'approved':
                    return s.isApproved && s.isActive;
                  case 'suspended':
                    return !s.isActive ||
                        s.effectiveVerificationStatus ==
                            VerificationStatus.rejected;
                  default:
                    return true;
                }
              }).toList();

              if (filtered.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'No sellers or shops in this filter',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final shop = filtered[idx];
                  final sellerAccount = shop.sellerUid != null
                      ? usersByUid[shop.sellerUid]
                      : null;
                  final statusColor = shop.isPubliclyVisible
                      ? AppColors.inStock
                      : (shop.effectiveVerificationStatus ==
                              VerificationStatus.rejected
                          ? AppColors.red
                          : AppColors.orangeDark);

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              BazaarImage(
                                imageUrl: shop.imageUrl,
                                width: 56,
                                height: 56,
                                fallbackIcon: Icons.storefront_rounded,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      shop.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                    ),
                                    Text(
                                      'Owner: ${shop.ownerName} • ${shop.phone} • Area: ${shop.areaName}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (sellerAccount != null)
                                      Text(
                                        'Seller Account: ${sellerAccount.email} (${sellerAccount.isActive ? "Active" : "Suspended"})',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  shop.effectiveVerificationStatus.value
                                      .toUpperCase(),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!shop.isApproved || !shop.isActive)
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.secondaryDark,
                                  ),
                                  onPressed: () => ref
                                      .read(shopRepositoryProvider)
                                      .setShopApprovalAndActive(
                                        adminUid: adminUid,
                                        shop: shop,
                                        isApproved: true,
                                        isActive: true,
                                      ),
                                  icon: const Icon(Icons.verified_rounded, size: 17),
                                  label: const Text('Approve & Activate'),
                                ),
                              if (!shop.isApproved)
                                OutlinedButton.icon(
                                  onPressed: () => _openRejectDialog(
                                    context,
                                    adminUid,
                                    shop,
                                  ),
                                  icon: const Icon(
                                    Icons.cancel_outlined,
                                    size: 17,
                                    color: AppColors.red,
                                  ),
                                  label: const Text(
                                    'Reject',
                                    style: TextStyle(color: AppColors.red),
                                  ),
                                ),
                              if (shop.isApproved && shop.isActive)
                                OutlinedButton.icon(
                                  onPressed: () => ref
                                      .read(shopRepositoryProvider)
                                      .setShopApprovalAndActive(
                                        adminUid: adminUid,
                                        shop: shop,
                                        isApproved: true,
                                        isActive: false,
                                        verificationStatus:
                                            VerificationStatus.suspended,
                                      ),
                                  icon: const Icon(
                                    Icons.pause_circle_outline_rounded,
                                    size: 17,
                                    color: AppColors.red,
                                  ),
                                  label: const Text(
                                    'Suspend',
                                    style: TextStyle(color: AppColors.red),
                                  ),
                                ),
                              OutlinedButton.icon(
                                onPressed: () => _showShopOrdersAndProductsSheet(
                                  context,
                                  shop,
                                  products,
                                  orders,
                                ),
                                icon: const Icon(Icons.visibility_outlined, size: 17),
                                label: Text(() {
                                  final vDocs = ref
                                      .watch(
                                          shopVerificationProvider(shop.shopId))
                                      .value
                                      ?.verificationDocs;
                                  final count = (vDocs != null &&
                                          vDocs.isNotEmpty)
                                      ? vDocs.length
                                      : shop.verificationDocs.length;
                                  return 'Docs ($count) & Data';
                                }()),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _openShopFormDialog(
                                  context,
                                  adminUid: adminUid,
                                  existing: shop,
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text('Edit Shop'),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.red,
                                ),
                                onPressed: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Delete Shop?'),
                                      content: Text(
                                        'Permanently delete "${shop.name}" from Firestore? This cannot be undone.',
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
                                          child: const Text('Delete Shop'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true) return;
                                  try {
                                    await ref
                                        .read(shopRepositoryProvider)
                                        .deleteShop(
                                          adminUid: adminUid,
                                          shop: shop,
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Deleted shop "${shop.name}".',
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
                                  size: 17,
                                  color: AppColors.red,
                                ),
                                label: const Text('Delete'),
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

class _RejectShopDialog extends StatefulWidget {
  const _RejectShopDialog({
    required this.shopName,
    required this.onReject,
  });

  final String shopName;
  final Future<void> Function(String reason) onReject;

  @override
  State<_RejectShopDialog> createState() => _RejectShopDialogState();
}

class _RejectShopDialogState extends State<_RejectShopDialog> {
  final _reasonCtrl = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reject ${widget.shopName}'),
      content: TextField(
        controller: _reasonCtrl,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Reason / Verification Note',
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: _saving
              ? null
              : () async {
                  setState(() => _saving = true);
                  try {
                    await widget.onReject(_reasonCtrl.text.trim());
                    if (context.mounted) Navigator.of(context).pop();
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
          child: const Text('Reject Application'),
        ),
      ],
    );
  }
}
