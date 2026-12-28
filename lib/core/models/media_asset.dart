import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

/// Separate media document stored in `media/{mediaId}`.
///
/// The CDN publisher job reads changed `media` documents via `updatedAt`,
/// decodes [fullDataUri] (<= 100 KB raw JPEG) and [thumbDataUri] (<= 10 KB raw
/// JPEG), and uploads static image files to Cloudflare Pages.
class MediaAsset {
  const MediaAsset({
    required this.mediaId,
    required this.shopId,
    required this.targetType,
    required this.targetId,
    required this.fullDataUri,
    required this.thumbDataUri,
    required this.fullBytes,
    required this.thumbBytes,
    this.mimeType = 'image/jpeg',
    this.isDeleted = false,
    this.createdAt,
    this.updatedAt,
  });

  static const int maxFullRawBytes = 100 * 1024;
  static const int maxThumbRawBytes = 10 * 1024;
  static const int maxFullDataUriLength = 136600;
  static const int maxThumbDataUriLength = 13700;

  static const Set<String> allowedTargetTypes = <String>{
    'shop_logo',
    'shop_poster',
    'product_photo',
    'banner',
    'feed',
    'category',
  };

  final String mediaId;
  final String shopId;
  final String targetType;
  final String targetId;
  final String fullDataUri;
  final String thumbDataUri;
  final int fullBytes;
  final int thumbBytes;
  final String mimeType;
  final bool isDeleted;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory MediaAsset.fromMap(Map<String, dynamic> map, {String? id}) {
    return MediaAsset(
      mediaId: (map['mediaId'] as String? ?? id ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      targetType: (map['targetType'] as String? ?? 'product_photo').trim(),
      targetId: (map['targetId'] as String? ?? '').trim(),
      fullDataUri: (map['fullDataUri'] as String? ?? '').trim(),
      thumbDataUri: (map['thumbDataUri'] as String? ?? '').trim(),
      fullBytes: parseInt(map['fullBytes']),
      thumbBytes: parseInt(map['thumbBytes']),
      mimeType: (map['mimeType'] as String? ?? 'image/jpeg').trim(),
      isDeleted: map['isDeleted'] as bool? ?? false,
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return <String, dynamic>{
      'mediaId': mediaId,
      'shopId': shopId,
      'targetType': targetType,
      'targetId': targetId,
      'fullDataUri': fullDataUri,
      'thumbDataUri': thumbDataUri,
      'fullBytes': fullBytes,
      'thumbBytes': thumbBytes,
      'mimeType': mimeType,
      'isDeleted': isDeleted,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateMap() {
    return <String, dynamic>{
      'targetType': targetType,
      'targetId': targetId,
      'fullDataUri': fullDataUri,
      'thumbDataUri': thumbDataUri,
      'fullBytes': fullBytes,
      'thumbBytes': thumbBytes,
      'mimeType': mimeType,
      'isDeleted': isDeleted,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toSoftDeleteMap() {
    return <String, dynamic>{
      'isDeleted': true,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  MediaAsset copyWith({
    String? mediaId,
    String? shopId,
    String? targetType,
    String? targetId,
    String? fullDataUri,
    String? thumbDataUri,
    int? fullBytes,
    int? thumbBytes,
    String? mimeType,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MediaAsset(
      mediaId: mediaId ?? this.mediaId,
      shopId: shopId ?? this.shopId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      fullDataUri: fullDataUri ?? this.fullDataUri,
      thumbDataUri: thumbDataUri ?? this.thumbDataUri,
      fullBytes: fullBytes ?? this.fullBytes,
      thumbBytes: thumbBytes ?? this.thumbBytes,
      mimeType: mimeType ?? this.mimeType,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
