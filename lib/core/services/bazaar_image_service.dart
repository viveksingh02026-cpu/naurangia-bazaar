import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

enum BazaarImageSlot {
  shopLogo(
    maxDimension: 600,
    pickMaxDimension: 900,
    maxEncodedLength: 135000,
  ),
  shopPoster(
    maxDimension: 1280,
    pickMaxDimension: 1600,
    maxEncodedLength: 270000,
  ),
  productPhoto(
    maxDimension: 720,
    pickMaxDimension: 1000,
    maxEncodedLength: 135000,
  ),
  adBanner(
    maxDimension: 1280,
    pickMaxDimension: 1600,
    maxEncodedLength: 250000,
  ),
  verificationDoc(
    maxDimension: 900,
    pickMaxDimension: 1200,
    maxEncodedLength: 110000,
  ),
  upiQr(
    maxDimension: 600,
    pickMaxDimension: 900,
    maxEncodedLength: 90000,
  );

  const BazaarImageSlot({
    required this.maxDimension,
    required this.pickMaxDimension,
    required this.maxEncodedLength,
  });

  final int maxDimension;
  final int pickMaxDimension;
  final int maxEncodedLength;
}

enum BazaarImageSource {
  camera,
  gallery,
}

class BazaarPickedImage {
  const BazaarPickedImage({
    required this.dataUri,
    required this.width,
    required this.height,
    required this.rawByteLength,
  });

  final String dataUri;
  final int width;
  final int height;
  final int rawByteLength;

  double get kilobytes => rawByteLength / 1024;
}

typedef RawImagePickerFn = Future<Uint8List?> Function(
  BazaarImageSource source,
  BazaarImageSlot slot,
);

/// Handles cross-platform (Android + Web) live camera capture, gallery upload,
/// orientation fix, and JPEG compression for free-tier Firestore image slots.
class BazaarImageService {
  BazaarImageService({
    RawImagePickerFn? rawPicker,
    this.useIsolate = true,
  }) : _rawPicker = rawPicker ?? _defaultPicker;

  final RawImagePickerFn _rawPicker;
  final bool useIsolate;

  static Future<Uint8List?> _defaultPicker(
    BazaarImageSource source,
    BazaarImageSlot slot,
  ) async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: source == BazaarImageSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: slot.pickMaxDimension.toDouble(),
      maxHeight: slot.pickMaxDimension.toDouble(),
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (xFile == null) return null;
    return xFile.readAsBytes();
  }

  Future<BazaarPickedImage?> pickAndPrepareImage({
    required BazaarImageSource source,
    required BazaarImageSlot slot,
  }) async {
    final rawBytes = await _rawPicker(source, slot);
    if (rawBytes == null || rawBytes.isEmpty) {
      return null;
    }
    return compressImageBytes(rawBytes, slot: slot);
  }

  Future<BazaarPickedImage> compressImageBytes(
    Uint8List rawBytes, {
    required BazaarImageSlot slot,
  }) async {
    final payload = _CompressionRequest(
      bytes: rawBytes,
      maxDimension: slot.maxDimension,
      maxEncodedLength: slot.maxEncodedLength,
    );
    if (kIsWeb || !useIsolate) {
      return _compressSync(payload);
    }
    return compute(_compressSync, payload);
  }
}

class _CompressionRequest {
  const _CompressionRequest({
    required this.bytes,
    required this.maxDimension,
    required this.maxEncodedLength,
  });

  final Uint8List bytes;
  final int maxDimension;
  final int maxEncodedLength;
}

BazaarPickedImage _compressSync(_CompressionRequest req) {
  final decoded = img.decodeImage(req.bytes);
  if (decoded == null) {
    throw const FormatException('Unsupported or corrupted image format.');
  }

  var working = img.bakeOrientation(decoded);
  final longest = math.max(working.width, working.height);
  if (longest > req.maxDimension) {
    final scale = req.maxDimension / longest;
    working = img.copyResize(
      working,
      width: math.max(1, (working.width * scale).round()),
      height: math.max(1, (working.height * scale).round()),
      interpolation: img.Interpolation.linear,
    );
  }

  const prefix = 'data:image/jpeg;base64,';
  const qualitySteps = <int>[82, 70, 58, 46, 36];

  for (var resizeAttempt = 0; resizeAttempt < 4; resizeAttempt++) {
    for (final quality in qualitySteps) {
      final jpg = Uint8List.fromList(img.encodeJpg(working, quality: quality));
      final encoded = base64Encode(jpg);
      if (prefix.length + encoded.length <= req.maxEncodedLength) {
        return BazaarPickedImage(
          dataUri: '$prefix$encoded',
          width: working.width,
          height: working.height,
          rawByteLength: jpg.length,
        );
      }
    }

    if (working.width <= 160 || working.height <= 160) {
      break;
    }
    working = img.copyResize(
      working,
      width: math.max(1, (working.width * 0.78).round()),
      height: math.max(1, (working.height * 0.78).round()),
      interpolation: img.Interpolation.linear,
    );
  }

  throw StateError('Image exceeds maximum upload size even after compression.');
}
