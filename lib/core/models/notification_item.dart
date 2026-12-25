import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class AppNotification {
  const AppNotification({
    required this.notificationId,
    this.recipientUid,
    this.recipientRole = 'all',
    this.shopId,
    required this.title,
    required this.body,
    this.type = 'system',
    this.relatedId,
    this.isRead = false,
    this.createdAt,
  });

  final String notificationId;
  final String? recipientUid;
  final String recipientRole; // 'all', 'customer', 'seller', 'admin'
  final String? shopId;
  final String title;
  final String body;
  final String type; // 'order', 'approval', 'promo', 'support', 'system'
  final String? relatedId;
  final bool isRead;
  final DateTime? createdAt;

  factory AppNotification.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final rawUid = (map['recipientUid'] as String?)?.trim();
    final rawShopId = (map['shopId'] as String?)?.trim();
    final rawRelatedId = (map['relatedId'] as String?)?.trim();
    return AppNotification(
      notificationId:
          (map['notificationId'] as String?)?.trim().isNotEmpty == true
              ? (map['notificationId'] as String).trim()
              : (documentId ?? ''),
      recipientUid: (rawUid == null || rawUid.isEmpty) ? null : rawUid,
      recipientRole: (map['recipientRole'] as String? ?? 'all').trim(),
      shopId: (rawShopId == null || rawShopId.isEmpty) ? null : rawShopId,
      title: (map['title'] as String? ?? '').trim(),
      body: (map['body'] as String? ?? '').trim(),
      type: (map['type'] as String? ?? 'system').trim(),
      relatedId:
          (rawRelatedId == null || rawRelatedId.isEmpty) ? null : rawRelatedId,
      isRead: parseBool(map['isRead'], fallback: false),
      createdAt: parseFirestoreDate(map['createdAt']),
    );
  }

  factory AppNotification.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return AppNotification.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'notificationId': notificationId,
      'recipientUid': recipientUid,
      'recipientRole': recipientRole,
      'shopId': shopId,
      'title': title.trim(),
      'body': body.trim(),
      'type': type,
      'relatedId': relatedId,
      'isRead': isRead,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
