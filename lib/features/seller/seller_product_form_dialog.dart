import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';

Future<void> showSellerProductFormDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String sellerUid,
  required String shopId,
  required List<MarketCategory> categories,
  Product? existing,
}) async {
  final strings = ref.read(appStringsProvider);
  final formKey = GlobalKey<FormState>();
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final nameHiCtrl = TextEditingController(text: existing?.nameHi ?? '');
  final brandCtrl = TextEditingController(text: existing?.brand ?? '');
  final priceCtrl = TextEditingController(
    text: existing != null ? existing.price.toString() : '',
  );
  final qtyCtrl = TextEditingController(
    text: existing != null ? existing.quantity.toString() : '1',
  );
  final descCtrl = TextEditingController(text: existing?.description ?? '');
  final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');

  var selectedCategoryId = existing?.categoryId ??
      (categories.isNotEmpty ? categories.first.categoryId : 'general');
  if (categories.isNotEmpty &&
      !categories.any((c) => c.categoryId == selectedCategoryId)) {
    selectedCategoryId = categories.first.categoryId;
  }

  var selectedUnit = existing?.unit ?? 'kg';
  if (!AppConfig.supportedUnits.contains(selectedUnit)) {
    selectedUnit = AppConfig.supportedUnits.first;
  }

  var stockStatus = existing?.stockStatus ?? StockStatus.inStock;
  var isActive = existing?.isActive ?? true;
  var saving = false;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null
                  ? (strings.isHindi ? 'नया उत्पाद जोड़ें' : 'Add Product')
                  : (strings.isHindi ? 'उत्पाद संपादित करें' : 'Edit Product'),
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameCtrl,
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
                        controller: nameHiCtrl,
                        decoration: InputDecoration(
                          labelText: strings.isHindi
                              ? 'उत्पाद का नाम (हिन्दी - वैकल्पिक)'
                              : 'Hindi Name (Optional)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: brandCtrl,
                        decoration: InputDecoration(
                          labelText: strings.isHindi ? 'ब्रांड *' : 'Brand *',
                        ),
                        validator: (v) =>
                            (v?.trim().isEmpty ?? true) ? 'Required' : null,
                      ),
                      const SizedBox(height: 10),
                      if (categories.isNotEmpty)
                        DropdownButtonFormField<String>(
                          initialValue: selectedCategoryId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText:
                                strings.isHindi ? 'श्रेणी *' : 'Category *',
                          ),
                          items: categories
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
                              setDialogState(() => selectedCategoryId = v);
                            }
                          },
                        )
                      else
                        TextFormField(
                          initialValue: selectedCategoryId,
                          decoration: const InputDecoration(
                            labelText: 'Category ID *',
                          ),
                          onChanged: (v) => selectedCategoryId = v.trim(),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: priceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? 'दाम (₹) *'
                                    : 'Price (₹) *',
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
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: qtyCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? 'मात्रा *'
                                    : 'Quantity *',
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
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedUnit,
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
                            setDialogState(() => selectedUnit = v);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<StockStatus>(
                        initialValue: stockStatus,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText:
                              strings.isHindi ? 'स्टॉक स्थिति' : 'Stock Status',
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
                            setDialogState(() => stockStatus = v);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: strings.isHindi
                              ? 'विवरण (वैकल्पिक)'
                              : 'Description (Optional)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: imageCtrl,
                        decoration: InputDecoration(
                          labelText: strings.isHindi
                              ? 'फोटो HTTPS लिंक (वैकल्पिक)'
                              : 'Product Photo HTTPS URL (Optional)',
                        ),
                        validator: (v) =>
                            ContactLauncher.isValidImageUrl(v ?? '')
                                ? null
                                : 'Enter a valid http/https URL or leave blank',
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: Text(
                          strings.isHindi
                              ? 'ग्राहकों को दिखाएँ'
                              : 'Visible to Customers',
                        ),
                        value: isActive,
                        onChanged: (v) => setDialogState(() => isActive = v),
                      ),
                    ],
                  ),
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
                          final product = Product(
                            productId: existing?.productId ?? '',
                            shopId: shopId,
                            name: nameCtrl.text.trim(),
                            nameHi: nameHiCtrl.text.trim(),
                            brand: brandCtrl.text.trim(),
                            categoryId: selectedCategoryId,
                            price: double.parse(priceCtrl.text.trim()),
                            quantity: double.parse(qtyCtrl.text.trim()),
                            unit: selectedUnit,
                            stockStatus: stockStatus,
                            imageUrl: imageCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            isActive: isActive,
                            isModeratedBlocked:
                                existing?.isModeratedBlocked ?? false,
                          );
                          await ref.read(productRepositoryProvider).saveProduct(
                                actorUid: sellerUid,
                                actorRole: UserRole.seller,
                                product: product,
                                previous: existing,
                              );
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          }
                        } finally {
                          if (context.mounted) {
                            setDialogState(() => saving = false);
                          }
                        }
                      },
                child: Text(
                  saving
                      ? (strings.isHindi ? 'सहेजा जा रहा है...' : 'Saving...')
                      : (strings.isHindi ? 'सहेजें' : 'Save Product'),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
