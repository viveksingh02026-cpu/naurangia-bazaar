import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';

/// Bilingual photo upload widget supporting Live Camera, Gallery upload, and
/// optional HTTPS URL entry for shop logos, shop poster banners, and products.
class BazaarImagePickerField extends ConsumerStatefulWidget {
  const BazaarImagePickerField({
    super.key,
    required this.slot,
    required this.controller,
    required this.strings,
    this.enabled = true,
    this.onChanged,
  });

  final BazaarImageSlot slot;
  final TextEditingController controller;
  final AppStrings strings;
  final bool enabled;
  final VoidCallback? onChanged;

  @override
  ConsumerState<BazaarImagePickerField> createState() =>
      _BazaarImagePickerFieldState();
}

class _BazaarImagePickerFieldState
    extends ConsumerState<BazaarImagePickerField> {
  late final TextEditingController _urlCtrl;
  bool _showUrlField = false;
  bool _processing = false;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final initial = widget.controller.text.trim();
    final isWebUrl =
        initial.startsWith('http://') || initial.startsWith('https://');
    _urlCtrl = TextEditingController(text: isWebUrl ? initial : '');
    _showUrlField = isWebUrl;
    widget.controller.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant BazaarImagePickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromController);
      widget.controller.addListener(_syncFromController);
      _syncFromController();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _urlCtrl.dispose();
    super.dispose();
  }

  void _syncFromController() {
    if (!mounted) return;
    final val = widget.controller.text.trim();
    if (val.startsWith('http://') || val.startsWith('https://')) {
      if (_urlCtrl.text != val) {
        _urlCtrl.text = val;
      }
      _showUrlField = true;
    } else if (val.isEmpty && _urlCtrl.text.isNotEmpty) {
      _urlCtrl.clear();
    }
    setState(() {});
  }

  String _title() {
    final hi = widget.strings.isHindi;
    switch (widget.slot) {
      case BazaarImageSlot.shopPoster:
        return hi
            ? 'दुकान का बड़ा पोस्टर / बैनर फ़ोटो'
            : 'Shop Poster / Banner Photo (Poster Size)';
      case BazaarImageSlot.shopLogo:
        return hi ? 'दुकान का फ़ोटो / लोगो' : 'Shop Photo / Logo';
      case BazaarImageSlot.categoryLogo:
        return hi ? 'श्रेणी लोगो / फ़ोटो' : 'Category Logo / Image';
      case BazaarImageSlot.productPhoto:
        return hi ? 'सामान का फ़ोटो' : 'Product Photo';
      case BazaarImageSlot.adBanner:
        return hi ? 'ऑफ़र / विज्ञापन बैनर फ़ोटो' : 'Promotional Banner Image';
      case BazaarImageSlot.verificationDoc:
        return hi
            ? 'दुकान सत्यापन दस्तावेज़ फ़ोटो'
            : 'Shop Verification Document Photo';
      case BazaarImageSlot.upiQr:
        return hi ? 'UPI पेमेंट QR कोड फ़ोटो' : 'Shop UPI QR Code Photo';
      case BazaarImageSlot.mediaFull:
        return hi ? 'फ़ोटो (अधिकतम 100 KB)' : 'Photo (Max 100 KB)';
      case BazaarImageSlot.mediaThumb:
        return hi ? 'थंबनेल फ़ोटो (अधिकतम 10 KB)' : 'Thumbnail (Max 10 KB)';
    }
  }

  String _helper() {
    final hi = widget.strings.isHindi;
    switch (widget.slot) {
      case BazaarImageSlot.shopPoster:
        return hi
            ? 'दुकान / स्टोरी बैनर फ़ोटो (2.4:1 आकार में दिखेगा)'
            : 'Wide storefront poster or story/update banner (2.4:1)';
      case BazaarImageSlot.shopLogo:
        return hi
            ? 'कैमरा या गैलरी से दुकान की पहचान का फ़ोटो अपलोड करें'
            : 'Capture live with camera or pick your shop profile photo from gallery';
      case BazaarImageSlot.categoryLogo:
        return hi
            ? 'होम व श्रेणी कार्ड के लिए साफ़ वर्गाकार लोगो अपलोड करें'
            : 'Upload a clean square logo for Home & Category cards (optional)';
      case BazaarImageSlot.productPhoto:
        return hi
            ? 'सामान की लाइव फ़ोटो खींचें या गैलरी से अपलोड करें'
            : 'Take a live camera photo or choose a product photo from gallery';
      case BazaarImageSlot.adBanner:
        return hi
            ? 'होम स्लाइडर के लिए स्लिम बैनर (1200×420 • 2.85:1)'
            : 'Slim promotional banner for Home slider (1200×420 • 2.85:1)';
      case BazaarImageSlot.verificationDoc:
        return hi
            ? 'दुकान लाइसेंस, आधार या GST दस्तावेज़ की साफ़ फ़ोटो अपलोड करें'
            : 'Upload clear photo of shop registration, GST/Udyam, or owner ID';
      case BazaarImageSlot.upiQr:
        return hi
            ? 'ग्राहकों के ऑनलाइन UPI पेमेंट के लिए अपना QR कोड अपलोड करें'
            : 'Upload your PhonePe / GPay / Paytm QR image for customer checkout';
      case BazaarImageSlot.mediaFull:
        return hi
            ? 'Cloudflare CDN के लिए कंप्रेस्ड फ़ुल फ़ोटो (<= 100 KB)'
            : 'Compressed full image for Cloudflare CDN (<= 100 KB)';
      case BazaarImageSlot.mediaThumb:
        return hi
            ? 'कार्ड और लिस्ट के लिए हल्का थंबनेल (<= 10 KB)'
            : 'Lightweight thumbnail for cards and lists (<= 10 KB)';
    }
  }

  Future<void> _pick(BazaarImageSource source) async {
    if (_processing || !widget.enabled) return;
    setState(() {
      _processing = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final result =
          await ref.read(bazaarImageServiceProvider).pickAndPrepareImage(
                source: source,
                slot: widget.slot,
              );
      if (!mounted) return;
      if (result == null) {
        setState(() => _processing = false);
        return;
      }
      _urlCtrl.clear();
      widget.controller.text = result.dataUri;
      widget.onChanged?.call();
      final kb = result.kilobytes.toStringAsFixed(0);
      setState(() {
        _showUrlField = false;
        _statusMessage = widget.strings.isHindi
            ? '${result.width}×${result.height} • $kb KB तैयार'
            : '${result.width}×${result.height} • $kb KB compressed & ready';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = widget.strings.isHindi
            ? 'फ़ोटो लोड नहीं हो सकी: $e'
            : 'Could not prepare photo: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _processing = false);
      }
    }
  }

  void _clearImage() {
    widget.controller.clear();
    _urlCtrl.clear();
    widget.onChanged?.call();
    setState(() {
      _statusMessage = null;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.controller.text.trim();
    final hasImage = current.isNotEmpty;
    final hi = widget.strings.isHindi;
    final isPoster = widget.slot == BazaarImageSlot.shopPoster;
    final isBanner = widget.slot == BazaarImageSlot.adBanner;
    final isWide = isPoster || isBanner;

    final previewBox = isWide
        ? Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: isBanner ? 138 : 152),
              child: AspectRatio(
                aspectRatio: isBanner ? 2.85 : 2.4,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: hasImage
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            BazaarImage(
                              imageUrl: current,
                              borderRadius: 13,
                              fit: BoxFit.cover,
                              fallbackIcon: Icons.panorama_outlined,
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                ),
                                onPressed: () => showBazaarImagePreviewDialog(
                                  context,
                                  imageUrl: current,
                                  title: _title(),
                                ),
                                icon: const Icon(
                                  Icons.zoom_out_map_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  hi ? 'बड़ा देखें' : 'Preview',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 26,
                                  color: AppColors.primary
                                      .withValues(alpha: 0.75),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    isBanner
                                        ? (hi
                                            ? 'बैनर प्रीव्यू (2.85:1)'
                                            : 'Banner preview (2.85:1)')
                                        : (hi
                                            ? 'पोस्टर / बैनर प्रीव्यू (2.4:1)'
                                            : 'Poster / story banner (2.4:1)'),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          )
        : InkWell(
            onTap: hasImage
                ? () => showBazaarImagePreviewDialog(
                      context,
                      imageUrl: current,
                      title: _title(),
                    )
                : null,
            borderRadius: BorderRadius.circular(12),
            child: BazaarImage(
              imageUrl: current,
              width: 84,
              height: 84,
              fallbackIcon: widget.slot == BazaarImageSlot.shopLogo
                  ? Icons.storefront_rounded
                  : Icons.shopping_bag_outlined,
            ),
          );

    final compactPad = const EdgeInsets.symmetric(horizontal: 8, vertical: 6);
    final compactMinSize = const Size(0, 34);
    final cameraBtn = FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        padding: compactPad,
        minimumSize: compactMinSize,
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: (!_processing && widget.enabled)
          ? () => _pick(BazaarImageSource.camera)
          : null,
      icon: const Icon(Icons.photo_camera_rounded, size: 16),
      label: Text(
        hi ? 'लाइव कैमरा' : 'Live Camera',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
    final galleryBtn = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: compactPad,
        minimumSize: compactMinSize,
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: (!_processing && widget.enabled)
          ? () => _pick(BazaarImageSource.gallery)
          : null,
      icon: const Icon(Icons.photo_library_outlined, size: 16),
      label: Text(
        hi ? 'गैलरी' : 'Gallery',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
    final urlBtn = TextButton.icon(
      style: TextButton.styleFrom(
        padding: compactPad,
        minimumSize: compactMinSize,
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: (!_processing && widget.enabled)
          ? () => setState(() => _showUrlField = !_showUrlField)
          : null,
      icon: const Icon(Icons.link_rounded, size: 16),
      label: Text(
        _showUrlField
            ? (hi ? 'लिंक छिपाएँ' : 'Hide URL')
            : (hi ? 'लिंक डालें' : 'Paste URL'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
    final removeBtn = (hasImage && widget.enabled && !_processing)
        ? TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.red,
              padding: compactPad,
              minimumSize: compactMinSize,
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _clearImage,
            icon: const Icon(Icons.delete_outline_rounded, size: 16),
            label: Text(
              hi ? 'हटाएँ' : 'Remove',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          )
        : null;

    final actionButtons = LayoutBuilder(
      builder: (context, btnConstraints) {
        if (btnConstraints.maxWidth >= 420) {
          return Row(
            children: [
              Expanded(child: cameraBtn),
              const SizedBox(width: 6),
              Expanded(child: galleryBtn),
              const SizedBox(width: 6),
              Expanded(child: urlBtn),
              if (removeBtn != null) ...[
                const SizedBox(width: 6),
                Expanded(child: removeBtn),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: cameraBtn),
                const SizedBox(width: 6),
                Expanded(child: galleryBtn),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: urlBtn),
                if (removeBtn != null) ...[
                  const SizedBox(width: 6),
                  Expanded(child: removeBtn),
                ],
              ],
            ),
          ],
        );
      },
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isWide
            ? AppColors.primarySoft.withValues(alpha: 0.35)
            : AppColors.surfaceMuted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isWide
              ? AppColors.primary.withValues(alpha: 0.3)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isWide
                    ? Icons.panorama_rounded
                    : (widget.slot == BazaarImageSlot.shopLogo
                        ? Icons.storefront_rounded
                        : Icons.shopping_bag_outlined),
                size: 20,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _title(),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (isWide)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isBanner
                        ? '2.85:1'
                        : (hi ? 'पोस्टर 2.4:1' : 'Banner 2.4:1'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _helper(),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          if (isWide) ...[
            previewBox,
            const SizedBox(height: 10),
            actionButtons,
          ] else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 340) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      previewBox,
                      const SizedBox(height: 10),
                      actionButtons,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    previewBox,
                    const SizedBox(width: 12),
                    Expanded(child: actionButtons),
                  ],
                );
              },
            ),
          if (_processing) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hi
                        ? 'फ़ोटो कंप्रेस व तैयार की जा रही है...'
                        : 'Preparing & optimizing photo...',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusMessage!,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.inStock,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.outOfStock,
                  ),
            ),
          ],
          if (_showUrlField) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: _urlCtrl,
              enabled: widget.enabled && !_processing,
              decoration: InputDecoration(
                labelText: hi
                    ? 'HTTPS फ़ोटो लिंक (वैकल्पिक)'
                    : 'Image HTTPS URL (Optional)',
                hintText: 'https://...',
              ),
              onChanged: (val) {
                widget.controller.text = val.trim();
                widget.onChanged?.call();
              },
              validator: (v) {
                final fullValue = widget.controller.text.trim();
                if (fullValue.startsWith('data:image/')) {
                  return ContactLauncher.isValidImageUrl(
                    fullValue,
                    maxDataUriLength: widget.slot.maxEncodedLength,
                  )
                      ? null
                      : 'Uploaded photo exceeds limit';
                }
                return ContactLauncher.isValidImageUrl(v ?? '')
                    ? null
                    : (hi
                        ? 'सही http/https लिंक लिखें या खाली छोड़ें'
                        : 'Enter a valid http/https URL or leave blank');
              },
            ),
          ],
        ],
      ),
    );
  }
}
