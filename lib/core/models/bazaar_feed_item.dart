import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/utils/youtube_utils.dart';

enum BazaarFeedType {
  sellerStory('seller_story'),
  localUpdate('local_update'),
  howToUse('how_to_use');

  const BazaarFeedType(this.value);
  final String value;

  static BazaarFeedType fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'seller_story':
          return BazaarFeedType.sellerStory;
        case 'how_to_use':
          return BazaarFeedType.howToUse;
        case 'local_update':
        default:
          return BazaarFeedType.localUpdate;
      }
    }
    return BazaarFeedType.localUpdate;
  }

  String localizedLabel(String languageCode) {
    final hi = languageCode == 'hi';
    switch (this) {
      case BazaarFeedType.sellerStory:
        return hi ? 'दुकानदार की कहानी' : 'Seller Story';
      case BazaarFeedType.localUpdate:
        return hi ? 'बाज़ार अपडेट' : 'Local Update';
      case BazaarFeedType.howToUse:
        return hi ? 'ऐप गाइड वीडियो' : 'How to Use Video';
    }
  }
}

class BazaarFeedItem {
  const BazaarFeedItem({
    required this.feedId,
    required this.type,
    required this.title,
    this.titleHi = '',
    this.summary = '',
    this.content = '',
    this.imageUrl = '',
    this.youtubeUrl = '',
    this.linkedShopId = '',
    this.area = 'all',
    this.isPublished = true,
    this.priority = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String feedId;
  final BazaarFeedType type;
  final String title;
  final String titleHi;
  final String summary;
  final String content;
  final String imageUrl;
  final String youtubeUrl;
  final String linkedShopId;
  final String area;
  final bool isPublished;
  final int priority;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String localizedTitle(String languageCode) {
    if (languageCode == 'hi' && titleHi.trim().isNotEmpty) {
      return titleHi.trim();
    }
    return title.trim();
  }

  String get youtubeVideoId => YoutubeUtils.extractVideoId(youtubeUrl) ?? '';

  String? get youtubeThumbnailUrl => YoutubeUtils.thumbnailUrl(youtubeUrl);

  String get effectiveThumbnailUrl {
    if (type == BazaarFeedType.howToUse) {
      final yt = youtubeThumbnailUrl;
      if (yt != null && yt.isNotEmpty) return yt;
    }
    if (imageUrl.trim().isNotEmpty) return imageUrl.trim();
    return youtubeThumbnailUrl ?? '';
  }

  bool matchesArea(String selectedAreaId) {
    final normalizedSelected = selectedAreaId.trim().toLowerCase();
    final normalizedItem = area.trim().toLowerCase();
    if (normalizedSelected.isEmpty ||
        normalizedSelected == 'all' ||
        normalizedItem.isEmpty ||
        normalizedItem == 'all') {
      return true;
    }
    return normalizedItem == normalizedSelected;
  }

  factory BazaarFeedItem.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final rawArea = (map['area'] as String? ?? 'all').trim();
    return BazaarFeedItem(
      feedId: (map['feedId'] as String?)?.trim().isNotEmpty == true
          ? (map['feedId'] as String).trim()
          : (documentId ?? ''),
      type: BazaarFeedType.fromString(map['type']),
      title: (map['title'] as String? ?? '').trim(),
      titleHi: (map['titleHi'] as String? ?? '').trim(),
      summary: (map['summary'] as String? ?? '').trim(),
      content: (map['content'] as String? ?? '').trim(),
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      youtubeUrl: (map['youtubeUrl'] as String? ?? '').trim(),
      linkedShopId: (map['linkedShopId'] as String? ?? '').trim(),
      area: rawArea.isEmpty ? 'all' : rawArea,
      isPublished: parseBool(map['isPublished'], fallback: true),
      priority: parseInt(map['priority'], fallback: 0),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory BazaarFeedItem.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return BazaarFeedItem.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'feedId': feedId,
      'type': type.value,
      'title': title.trim(),
      'titleHi': titleHi.trim(),
      'summary': summary.trim(),
      'content': content.trim(),
      'imageUrl': imageUrl.trim(),
      'youtubeUrl': youtubeUrl.trim(),
      'linkedShopId': linkedShopId.trim().isEmpty ? null : linkedShopId.trim(),
      'area': area.trim().isEmpty ? 'all' : area.trim(),
      'isPublished': isPublished,
      'priority': priority,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateFirestoreMap() {
    return <String, dynamic>{
      'type': type.value,
      'title': title.trim(),
      'titleHi': titleHi.trim(),
      'summary': summary.trim(),
      'content': content.trim(),
      'imageUrl': imageUrl.trim(),
      'youtubeUrl': youtubeUrl.trim(),
      'linkedShopId': linkedShopId.trim().isEmpty ? null : linkedShopId.trim(),
      'area': area.trim().isEmpty ? 'all' : area.trim(),
      'isPublished': isPublished,
      'priority': priority,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  BazaarFeedItem copyWith({
    BazaarFeedType? type,
    String? title,
    String? titleHi,
    String? summary,
    String? content,
    String? imageUrl,
    String? youtubeUrl,
    String? linkedShopId,
    String? area,
    bool? isPublished,
    int? priority,
  }) {
    return BazaarFeedItem(
      feedId: feedId,
      type: type ?? this.type,
      title: title ?? this.title,
      titleHi: titleHi ?? this.titleHi,
      summary: summary ?? this.summary,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      linkedShopId: linkedShopId ?? this.linkedShopId,
      area: area ?? this.area,
      isPublished: isPublished ?? this.isPublished,
      priority: priority ?? this.priority,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
