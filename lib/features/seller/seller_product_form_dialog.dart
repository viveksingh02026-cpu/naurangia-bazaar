import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';

Future<void> showSellerProductFormDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String sellerUid,
  required String shopId,
  required List<MarketCategory> categories,
  Product? existing,
  UserRole actorRole = UserRole.seller,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _SellerProductFormDialog(
      sellerUid: sellerUid,
      shopId: shopId,
      categories: categories,
      existing: existing,
      actorRole: actorRole,
      outerContext: context,
    ),
  );
}

class _SellerProductFormDialog extends ConsumerStatefulWidget {
  const _SellerProductFormDialog({
    required this.sellerUid,
    required this.shopId,
    required this.categories,
    required this.existing,
    required this.actorRole,
    required this.outerContext,
  });

  final String sellerUid;
  final String shopId;
  final List<MarketCategory> categories;
  final Product? existing;
  final UserRole actorRole;
  final BuildContext outerContext;

  @override
  ConsumerState<_SellerProductFormDialog> createState() =>
      _SellerProductFormDialogState();
}

class _SellerProductFormDialogState
    extends ConsumerState<_SellerProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _nameHiCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _mrpCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _stockCountCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _imageCtrl;
  late final TextEditingController _image2Ctrl;
  late final TextEditingController _image3Ctrl;

  late bool _showExtraImages;
  late String _selectedCategoryId;
  late String _selectedUnit;
  late StockStatus _stockStatus;
  late bool _isActive;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _nameHiCtrl = TextEditingController(text: existing?.nameHi ?? '');
    _brandCtrl = TextEditingController(text: existing?.brand ?? '');
    _mrpCtrl = TextEditingController(
      text: existing?.mrp != null ? existing!.mrp.toString() : '',
    );
    _priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toString() : '',
    );
    _qtyCtrl = TextEditingController(
      text: existing != null ? existing.quantity.toString() : '1',
    );
    _stockCountCtrl = TextEditingController(
      text: existing != null ? existing.availableStockCount.toString() : '25',
    );
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    _imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final extraImages = existing?.imageUrls ?? const <String>[];
    _image2Ctrl = TextEditingController(
      text: extraImages.isNotEmpty ? extraImages[0] : '',
    );
    _image3Ctrl = TextEditingController(
      text: extraImages.length > 1 ? extraImages[1] : '',
    );

    _showExtraImages = extraImages.isNotEmpty;
    _selectedCategoryId = existing?.categoryId ??
        (widget.categories.isNotEmpty
            ? widget.categories.first.categoryId
            : 'general');
    if (widget.categories.isNotEmpty &&
        !widget.categories.any((c) => c.categoryId == _selectedCategoryId)) {
      _selectedCategoryId = widget.categories.first.categoryId;
    }

    _selectedUnit = existing?.unit ?? 'kg';
    if (!AppConfig.supportedUnits.contains(_selectedUnit)) {
      _selectedUnit = AppConfig.supportedUnits.first;
    }

    _stockStatus = existing?.stockStatus ?? StockStatus.inStock;
    _isActive = existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nameHiCtrl.dispose();
    _brandCtrl.dispose();
    _mrpCtrl.dispose();
    _priceCtrl.dispose();
    _qtyCtrl.dispose();
    _stockCountCtrl.dispose();
    _descCtrl.dispose();
    _imageCtrl.dispose();
    _image2Ctrl.dispose();
    _image3Ctrl.dispose();
    super.dispose();
  }

  int _computePreviewDiscount() {
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    final mrp = double.tryParse(_mrpCtrl.text.trim()) ?? 0;
    if (mrp > price && price >= 0 && mrp > 0) {
      return (((mrp - price) / mrp) * 100).round().clamp(1, 95);
    }
    return 0;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final price = double.parse(_priceCtrl.text.trim());
      final rawMrp = double.tryParse(_mrpCtrl.text.trim());
      final extraUrls = <String>[
        if (_image2Ctrl.text.trim().isNotEmpty) _image2Ctrl.text.trim(),
        if (_image3Ctrl.text.trim().isNotEmpty) _image3Ctrl.text.trim(),
      ];
      final existing = widget.existing;
      final product = Product(
        productId: existing?.productId ?? '',
        shopId: widget.shopId,
        name: _nameCtrl.text.trim(),
        nameHi: _nameHiCtrl.text.trim(),
        brand: _brandCtrl.text.trim(),
        categoryId: _selectedCategoryId,
        price: price,
        mrp: (rawMrp != null && rawMrp > price) ? rawMrp : null,
        quantity: double.parse(_qtyCtrl.text.trim()),
        unit: _selectedUnit,
        availableStockCount: int.tryParse(_stockCountCtrl.text.trim()) ?? 25,
        stockStatus: _stockStatus,
        imageUrl: _imageCtrl.text.trim(),
        imageUrls: extraUrls,
        description: _descCtrl.text.trim(),
        isActive: _isActive,
        isModeratedBlocked: existing?.isModeratedBlocked ?? false,
        approvalStatus: widget.actorRole.isAdminLevel
            ? (existing?.approvalStatus ?? ProductApprovalStatus.approved)
            : (existing == null
                ? ProductApprovalStatus.pending
                : existing.approvalStatus),
        approvalNote: existing?.approvalNote ?? '',
        isFeatured: existing?.isFeatured ?? false,
        orderCount: existing?.orderCount ?? 0,
      );
      await ref.read(productRepositoryProvider).saveProduct(
            actorUid: widget.sellerUid,
            actorRole: widget.actorRole,
            product: product,
            previous: existing,
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
      }
      if (widget.outerContext.mounted) {
        ScaffoldMessenger.of(widget.outerContext).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final existing = widget.existing;
    final previewDiscount = _computePreviewDiscount();

    return AlertDialog(
      title: Text(
        existing == null
            ? (strings.isHindi ? 'नया उत्पाद जोड़ें' : 'Add New Product')
            : (strings.isHindi ? 'उत्पाद संपादित करें' : 'Edit Product'),
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.actorRole.isAdminLevel)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      existing == null
                          ? (strings.isHindi
                              ? 'नया उत्पाद एडमिन स्वीकृति (Pending Approval) के बाद ग्राहकों को दिखेगा।'
                              : 'New products enter Pending Approval until approved by the Market Admin.')
                          : 'Approval status: ${strings.approvalLabel(existing.approvalStatus)}${existing.approvalNote.isNotEmpty ? " — ${existing.approvalNote}" : ""}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: strings.isHindi
                        ? 'उत्पाद का नाम (English) *'
                        : 'Product Name *',
                  ),
                  validator: (v) =>
                      (v?.trim().isEmpty ?? true) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _nameHiCtrl,
                  decoration: InputDecoration(
                    labelText: strings.isHindi
                        ? 'उत्पाद का नाम (हिन्दी - वैकल्पिक)'
                        : 'Hindi Name (Optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _brandCtrl,
                  decoration: InputDecoration(
                    labelText: strings.isHindi ? 'ब्रांड *' : 'Brand *',
                  ),
                  validator: (v) =>
                      (v?.trim().isEmpty ?? true) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                if (widget.categories.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          strings.isHindi ? 'श्रेणी *' : 'Product Category *',
                    ),
                    items: widget.categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.categoryId,
                            child: Text(
                              c.localizedName(strings.languageCode),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedCategoryId = v);
                      }
                    },
                  )
                else
                  TextFormField(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(
                      labelText: 'Category ID *',
                    ),
                    onChanged: (v) => _selectedCategoryId = v.trim(),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _mrpCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: strings.isHindi ? 'MRP (₹)' : 'MRP (₹)',
                        ),
                        validator: (v) {
                          final raw = v?.trim() ?? '';
                          if (raw.isEmpty) return null;
                          final mrp = double.tryParse(raw);
                          final sell = double.tryParse(_priceCtrl.text.trim()) ?? 0;
                          if (mrp == null || mrp < 0) return 'Invalid MRP';
                          if (mrp > 0 && mrp < sell) {
                            return 'MRP must be ≥ price';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _priceCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: strings.isHindi
                              ? 'बिक्री मूल्य (₹) *'
                              : 'Selling Price (₹) *',
                        ),
                        validator: (v) {
                          final parsed = double.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Valid price >= 0';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                if (previewDiscount > 0) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Auto Discount: $previewDiscount% OFF',
                        style: const TextStyle(
                          color: AppColors.inStock,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              strings.isHindi ? 'पैक मात्रा *' : 'Pack Qty *',
                        ),
                        validator: (v) {
                          final parsed = double.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'Must be > 0';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedUnit,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: strings.isHindi ? 'इकाई *' : 'Unit *',
                        ),
                        items: AppConfig.supportedUnits
                            .map(
                              (u) => DropdownMenuItem(
                                value: u,
                                child: Text(u),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedUnit = v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _stockCountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: strings.isHindi
                              ? 'उपलब्ध स्टॉक (संख्या)'
                              : 'Available Stock Units',
                        ),
                        validator: (v) {
                          final parsed = int.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Stock >= 0';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<StockStatus>(
                        initialValue: _stockStatus,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: strings.isHindi
                              ? 'उपलब्धता स्थिति'
                              : 'Availability',
                        ),
                        items: StockStatus.values
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  strings.stockLabel(s),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _stockStatus = v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.isHindi
                        ? 'उत्पाद विवरण (वैकल्पिक)'
                        : 'Product Description (Optional)',
                  ),
                ),
                const SizedBox(height: 12),
                BazaarImagePickerField(
                  slot: BazaarImageSlot.productPhoto,
                  controller: _imageCtrl,
                  strings: strings,
                  enabled: !_saving,
                  onChanged: () => setState(() {}),
                ),
                if (!_showExtraImages)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _showExtraImages = true),
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 17),
                      label: Text(
                        strings.isHindi
                            ? 'अतिरिक्त फ़ोटो जोड़ें (अधिकतम 2)'
                            : 'Add More Product Photos (Optional)',
                      ),
                    ),
                  )
                else ...[
                  const SizedBox(height: 10),
                  BazaarImagePickerField(
                    slot: BazaarImageSlot.productPhoto,
                    controller: _image2Ctrl,
                    strings: strings,
                    enabled: !_saving,
                    onChanged: () => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  BazaarImagePickerField(
                    slot: BazaarImageSlot.productPhoto,
                    controller: _image3Ctrl,
                    strings: strings,
                    enabled: !_saving,
                    onChanged: () => setState(() {}),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  title: Text(
                    strings.isHindi
                        ? 'उत्पाद सक्रिय रखें'
                        : 'Product Active / Visible (when approved)',
                  ),
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(strings.isHindi ? 'रद्द करें' : 'Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(
            _saving
                ? (strings.isHindi ? 'सहेजा जा रहा है...' : 'Saving...')
                : (strings.isHindi ? 'सहेजें' : 'Save Product'),
          ),
        ),
      ],
    );
  }
}
