import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:naurangia_bazaar/core/models/media_asset.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/services/media_sync_service.dart';

class _InMemoryMediaDocStore implements MediaDocStore {
  final Map<String, Map<String, dynamic>> docs = <String, Map<String, dynamic>>{};
  int creates = 0;
  int updates = 0;

  @override
  Future<Map<String, dynamic>?> getDoc(String mediaId) async {
    final doc = docs[mediaId];
    return doc == null ? null : Map<String, dynamic>.from(doc);
  }

  @override
  Future<void> createDoc(String mediaId, Map<String, dynamic> data) async {
    creates += 1;
    docs[mediaId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<void> updateDoc(String mediaId, Map<String, dynamic> data) async {
    updates += 1;
    final existing = docs[mediaId] ?? <String, dynamic>{};
    docs[mediaId] = <String, dynamic>{...existing, ...data};
  }
}

String _makeSampleDataUri({int width = 800, int height = 600, int seed = 1}) {
  final canvas = img.Image(width: width, height: height);
  for (var y = 0; y < canvas.height; y++) {
    for (var x = 0; x < canvas.width; x++) {
      canvas.setPixelRgb(
        x,
        y,
        (x * 7 + y * 3 + seed) % 256,
        (x * 3 + y * 11 + seed) % 256,
        (x * 5 + y * 13 + seed) % 256,
      );
    }
  }
  final jpg = Uint8List.fromList(img.encodeJpg(canvas, quality: 85));
  return 'data:image/jpeg;base64,${base64Encode(jpg)}';
}

void main() {
  test('auto-creates and updates media/{mediaId} within Firestore rule limits for shop, product, and banner', () async {
    final store = _InMemoryMediaDocStore();
    final service = MediaSyncService(
      store: store,
      imageService: BazaarImageService(useIsolate: false),
    );

    // 1. Shop logo + poster save
    final logoUri = _makeSampleDataUri(width: 600, height: 600, seed: 10);
    final posterUri = _makeSampleDataUri(width: 1200, height: 675, seed: 20);
    await service.syncImage(
      mediaId: MediaSyncService.shopLogoMediaId('shop-1'),
      shopId: 'shop-1',
      targetType: 'shop_logo',
      targetId: 'shop-1',
      imageValue: logoUri,
    );
    await service.syncImage(
      mediaId: MediaSyncService.shopPosterMediaId('shop-1'),
      shopId: 'shop-1',
      targetType: 'shop_poster',
      targetId: 'shop-1',
      imageValue: posterUri,
    );

    // 2. Product photo save
    final prodUri = _makeSampleDataUri(width: 720, height: 720, seed: 30);
    await service.syncImage(
      mediaId: MediaSyncService.productPhotoMediaId('prod-1'),
      shopId: 'shop-1',
      targetType: 'product_photo',
      targetId: 'prod-1',
      imageValue: prodUri,
    );

    // 3. Banner photo save
    final bannerUri = _makeSampleDataUri(width: 1200, height: 420, seed: 40);
    await service.syncImage(
      mediaId: MediaSyncService.bannerPhotoMediaId('banner-1'),
      shopId: '__admin__',
      targetType: 'banner',
      targetId: 'banner-1',
      imageValue: bannerUri,
    );

    expect(store.creates, 4);
    expect(store.updates, 0);

    for (final entry in <String, ({String shopId, String type, String target})>{
      'shop_shop-1_logo': (shopId: 'shop-1', type: 'shop_logo', target: 'shop-1'),
      'shop_shop-1_poster': (shopId: 'shop-1', type: 'shop_poster', target: 'shop-1'),
      'prod_prod-1_0': (shopId: 'shop-1', type: 'product_photo', target: 'prod-1'),
      'banner_banner-1_0': (shopId: '__admin__', type: 'banner', target: 'banner-1'),
    }.entries) {
      final doc = store.docs[entry.key];
      expect(doc, isNotNull, reason: 'Missing media doc ${entry.key}');
      expect(doc!['mediaId'], entry.key);
      expect(doc['shopId'], entry.value.shopId);
      expect(doc['targetType'], entry.value.type);
      expect(doc['targetId'], entry.value.target);
      expect(doc['mimeType'], 'image/jpeg');
      expect(doc['isDeleted'], isFalse);
      expect(doc['fullBytes'] as int, inInclusiveRange(1, MediaAsset.maxFullRawBytes));
      expect(doc['thumbBytes'] as int, inInclusiveRange(1, MediaAsset.maxThumbRawBytes));
      expect((doc['fullDataUri'] as String).length, inInclusiveRange(27, MediaAsset.maxFullDataUriLength));
      expect((doc['thumbDataUri'] as String).length, inInclusiveRange(27, MediaAsset.maxThumbDataUriLength));
      expect((doc['fullDataUri'] as String).startsWith('data:image/jpeg;base64,'), isTrue);
      expect((doc['thumbDataUri'] as String).startsWith('data:image/jpeg;base64,'), isTrue);
    }

    // 4. Updating banner image triggers updateDoc (keeping mediaId/shopId/createdAt intact)
    await service.syncImage(
      mediaId: MediaSyncService.bannerPhotoMediaId('banner-1'),
      shopId: '__admin__',
      targetType: 'banner',
      targetId: 'banner-1',
      imageValue: _makeSampleDataUri(width: 1200, height: 420, seed: 55),
    );
    expect(store.updates, 1);
    expect(store.docs['banner_banner-1_0']!['isDeleted'], isFalse);

    // 5. Clearing banner image soft-deletes media doc (isDeleted: true)
    await service.syncImage(
      mediaId: MediaSyncService.bannerPhotoMediaId('banner-1'),
      shopId: '__admin__',
      targetType: 'banner',
      targetId: 'banner-1',
      imageValue: '',
    );
    expect(store.updates, 2);
    expect(store.docs['banner_banner-1_0']!['isDeleted'], isTrue);
  });
}
