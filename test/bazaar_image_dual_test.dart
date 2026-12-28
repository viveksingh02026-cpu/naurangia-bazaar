import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:naurangia_bazaar/core/models/media_asset.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';

void main() {
  test('compressDualImageBytes enforces full <= 100 KB and thumb <= 10 KB', () async {
    // Generate a detailed synthetic RGB image to exercise real JPEG compression.
    final canvas = img.Image(width: 1200, height: 900);
    for (var y = 0; y < canvas.height; y++) {
      for (var x = 0; x < canvas.width; x++) {
        canvas.setPixelRgb(
          x,
          y,
          (x * 7 + y * 3) % 256,
          (x * 3 + y * 11) % 256,
          (x * 5 + y * 13) % 256,
        );
      }
    }
    final inputBytes = Uint8List.fromList(img.encodePng(canvas));

    final service = BazaarImageService(useIsolate: false);
    final dual = await service.compressDualImageBytes(inputBytes);

    expect(dual.full.rawByteLength, greaterThan(0));
    expect(dual.full.rawByteLength, lessThanOrEqualTo(MediaAsset.maxFullRawBytes));
    expect(dual.full.dataUri.length, lessThanOrEqualTo(MediaAsset.maxFullDataUriLength));
    expect(dual.full.dataUri.startsWith('data:image/jpeg;base64,'), isTrue);

    expect(dual.thumb.rawByteLength, greaterThan(0));
    expect(dual.thumb.rawByteLength, lessThanOrEqualTo(MediaAsset.maxThumbRawBytes));
    expect(dual.thumb.dataUri.length, lessThanOrEqualTo(MediaAsset.maxThumbDataUriLength));
    expect(dual.thumb.dataUri.startsWith('data:image/jpeg;base64,'), isTrue);
  });
}
