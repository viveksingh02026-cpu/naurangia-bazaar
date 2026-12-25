import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

class Review {
  const Review({
    required this.reviewId,
    required this.shopId,
    this.shopName = '',
    this.productId,
    this.productName = '',
    this.orderId,
    required this.customerUid,
    required this.customerName,
    required this.rating,
    this.comment = '',
    this.sellerReply = '',
    this.isVisible = true,
    this.createdAt,
    this.updatedAt,
  });

  final String reviewId;
  final String shopId;
  final String shopName;
  final String? productId;
  final String productName;
  final String? orderId;
  final String customerUid;
  final String customerName;
  final int rating;
  final String comment;
  final String sellerReply;
  final bool isVisible;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Review.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final rawProductId = (map['productId'] as String?)?.trim();
    final rawOrderId = (map['orderId'] as String?)?.trim();
    return Review(
      reviewId: (map['reviewId'] as String?)?.trim().isNotEmpty == true
          ? (map['reviewId'] as String).trim()
          : (documentId ?? ''),
      shopId: (map['shopId'] as String? ?? '').trim(),
      shopName: (map['shopName'] as String? ?? '').trim(),
      productId: (rawProductId == null || rawProductId.isEmpty)
          ? null
          : rawProductId,
      productName: (map['productName'] as String? ?? '').trim(),
      orderId: (rawOrderId == null || rawOrderId.isEmpty) ? null : rawOrderId,
      customerUid: (map['customerUid'] as String? ?? '').trim(),
      customerName: (map['customerName'] as String? ?? '').trim(),
      rating: parseInt(map['rating'], fallback: 5).clamp(1, 5),
      comment: (map['comment'] as String? ?? '').trim(),
      sellerReply: (map['sellerReply'] as String? ?? '').trim(),
      isVisible: parseBool(map['isVisible'], fallback: true),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory Review.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Review.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'reviewId': reviewId,
      'shopId': shopId,
      'shopName': shopName.trim(),
      'productId': productId,
      'productName': productName.trim(),
      'orderId': orderId,
      'customerUid': customerUid,
      'customerName': customerName.trim(),
      'rating': rating.clamp(1, 5),
      'comment': comment.trim(),
      'sellerReply': sellerReply.trim(),
      'isVisible': isVisible,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
