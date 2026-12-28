import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:naurangia_bazaar/core/models/media_asset.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';

/// Storage abstraction for `media/{mediaId}` so production uses Firestore
/// while unit tests can verify exact create/update/soft-delete payloads.
abstract class MediaDocStore {
  Future<Map<String, dynamic>?> getDoc(String mediaId);
  Future<void> createDoc(String mediaId, Map<String, dynamic> data);
  Future<void> updateDoc(String mediaId, Map<String, dynamic> data);
}

class FirestoreMediaDocStore implements MediaDocStore {
  FirestoreMediaDocStore(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _doc(String mediaId) =>
      _firestore.collection('media').doc(mediaId);

  @override
  Future<Map<String, dynamic>?> getDoc(String mediaId) async {
    final snap = await _doc(mediaId).get();
    if (!snap.exists) return null;
    return snap.data();
  }

  @override
  Future<void> createDoc(String mediaId, Map<String, dynamic> data) =>
      _doc(mediaId).set(data);

  @override
  Future<void> updateDoc(String mediaId, Map<String, dynamic> data) =>
      _doc(mediaId).update(data);
}

/// Automatically generates and upserts `media/{mediaId}` (full <= 100 KB,
/// thumb <= 10 KB) whenever a shop, product, or banner photo is saved.
class MediaSyncService {
  MediaSyncService({
    FirebaseFirestore? firestore,
    MediaDocStore? store,
    BazaarImageService? imageService,
  })  : _store = store ??
            (firestore != null ? FirestoreMediaDocStore(firestore) : null),
        _imageService =
            imageService ?? BazaarImageService(useIsolate: !kIsWeb);

  final MediaDocStore? _store;
  final BazaarImageService _imageService;

  static String safeId(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (cleaned.length <= 100) return cleaned;
    return cleaned.substring(0, 100);
  }

  static String shopLogoMediaId(String shopId) => 'shop_${safeId(shopId)}_logo';

  static String shopPosterMediaId(String shopId) =>
      'shop_${safeId(shopId)}_poster';

  static String productPhotoMediaId(String productId, [int index = 0]) =>
      'prod_${safeId(productId)}_$index';

  static String bannerPhotoMediaId(String bannerId, [int index = 0]) =>
      'banner_${safeId(bannerId)}_$index';

  static String categoryLogoMediaId(String categoryId) =>
      'cat_${safeId(categoryId)}_0';

  static Uint8List? decodeRasterDataUri(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('data:image/')) return null;
    final commaIdx = trimmed.indexOf(';base64,');
    if (commaIdx == -1) return null;
    final payload = trimmed.substring(commaIdx + 8).trim();
    if (payload.isEmpty) return null;
    try {
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }

  Future<void> syncImage({
    required String mediaId,
    required String shopId,
    required String targetType,
    required String targetId,
    required String imageValue,
    bool skipIfUnchangedAndExists = false,
  }) async {
    final store = _store;
    if (store == null) return;
    final cleanId = mediaId.trim();
    final cleanShopId = shopId.trim();
    final cleanTargetId = targetId.trim();
    if (cleanId.isEmpty || cleanShopId.isEmpty || cleanTargetId.isEmpty) {
      return;
    }

    final trimmedUrl = imageValue.trim();
    if (trimmedUrl.isEmpty) {
      await softDelete(cleanId);
      return;
    }

    final rawBytes = decodeRasterDataUri(trimmedUrl);
    if (rawBytes == null || rawBytes.isEmpty) {
      // External HTTPS URL or non-raster value: no media doc upload required.
      return;
    }

    final existing = await store.getDoc(cleanId);
    if (skipIfUnchangedAndExists &&
        existing != null &&
        existing['isDeleted'] != true) {
      return;
    }

    final dual = await _imageService.compressDualImageBytes(rawBytes);
    final asset = MediaAsset(
      mediaId: cleanId,
      shopId: cleanShopId,
      targetType: targetType,
      targetId: cleanTargetId,
      fullDataUri: dual.full.dataUri,
      thumbDataUri: dual.thumb.dataUri,
      fullBytes: dual.full.rawByteLength,
      thumbBytes: dual.thumb.rawByteLength,
      mimeType: 'image/jpeg',
      isDeleted: false,
    );

    if (existing == null) {
      await store.createDoc(cleanId, asset.toCreateMap());
    } else {
      await store.updateDoc(cleanId, asset.toUpdateMap());
    }
  }

  Future<void> softDelete(String mediaId) async {
    final store = _store;
    if (store == null) return;
    final cleanId = mediaId.trim();
    if (cleanId.isEmpty) return;
    final existing = await store.getDoc(cleanId);
    if (existing != null && existing['isDeleted'] != true) {
      await store.updateDoc(cleanId, <String, dynamic>{
        'isDeleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }
}
