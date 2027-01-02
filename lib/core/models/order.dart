import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';

enum OrderStatus {
  pending('pending'),
  placed('placed'),
  confirmed('confirmed'),
  assigned('assigned'),
  packing('packing'),
  outForDelivery('out_for_delivery'),
  delivered('delivered'),
  cancelled('cancelled');

  const OrderStatus(this.value);
  final String value;

  static OrderStatus fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'pending':
          return OrderStatus.pending;
        case 'placed':
          return OrderStatus.placed;
        case 'confirmed':
          return OrderStatus.confirmed;
        case 'assigned':
          return OrderStatus.assigned;
        case 'packing':
          return OrderStatus.packing;
        case 'out_for_delivery':
        case 'outfordelivery':
          return OrderStatus.outForDelivery;
        case 'delivered':
          return OrderStatus.delivered;
        case 'cancelled':
        case 'canceled':
          return OrderStatus.cancelled;
      }
    }
    return OrderStatus.placed;
  }
}

enum PaymentMethod {
  cod('cod'),
  upi('upi');

  const PaymentMethod(this.value);
  final String value;

  static PaymentMethod fromString(Object? raw) {
    if (raw is String && raw.trim().toLowerCase() == 'upi') {
      return PaymentMethod.upi;
    }
    return PaymentMethod.cod;
  }
}

enum PaymentStatus {
  pending('pending'),
  submitted('submitted'),
  verified('verified'),
  paid('paid'),
  failed('failed');

  const PaymentStatus(this.value);
  final String value;

  static PaymentStatus fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'pending':
          return PaymentStatus.pending;
        case 'submitted':
          return PaymentStatus.submitted;
        case 'verified':
          return PaymentStatus.verified;
        case 'paid':
          return PaymentStatus.paid;
        case 'failed':
          return PaymentStatus.failed;
      }
    }
    return PaymentStatus.pending;
  }
}

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.productName,
    this.productNameHi = '',
    this.brand = '',
    this.unitLabel = '',
    required this.quantity,
    required this.unitPrice,
    required this.mrp,
    this.imageUrl = '',
  });

  final String productId;
  final String productName;
  final String productNameHi;
  final String brand;
  final String unitLabel;
  final int quantity;
  final double unitPrice;
  final double mrp;
  final String imageUrl;

  double get lineTotal => unitPrice * quantity;
  double get lineSavings =>
      (mrp > unitPrice ? (mrp - unitPrice) : 0.0) * quantity;

  static String _safeString(Object? raw) => raw is String ? raw.trim() : '';

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    final unitPrice = parseDouble(map['unitPrice'], fallback: 0);
    final mrp = parseDouble(map['mrp'], fallback: unitPrice);
    return OrderItem(
      productId: _safeString(map['productId']),
      productName: _safeString(map['productName']),
      productNameHi: _safeString(map['productNameHi']),
      brand: _safeString(map['brand']),
      unitLabel: _safeString(map['unitLabel']),
      quantity: parseInt(map['quantity'], fallback: 1).clamp(1, 999),
      unitPrice: unitPrice,
      mrp: mrp < unitPrice ? unitPrice : mrp,
      imageUrl: _safeString(map['imageUrl']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'productId': productId,
      'productName': productName.trim(),
      'productNameHi': productNameHi.trim(),
      'brand': brand.trim(),
      'unitLabel': unitLabel.trim(),
      'quantity': quantity.clamp(1, 999),
      'unitPrice': unitPrice,
      'mrp': mrp < unitPrice ? unitPrice : mrp,
      'lineTotal': lineTotal,
      'imageUrl': imageUrl.trim(),
    };
  }
}

class OrderStatusEvent {
  const OrderStatusEvent({
    required this.status,
    required this.note,
    required this.updatedByUid,
    this.at,
  });

  final OrderStatus status;
  final String note;
  final String updatedByUid;
  final DateTime? at;

  factory OrderStatusEvent.fromMap(Map<String, dynamic> map) {
    return OrderStatusEvent(
      status: OrderStatus.fromString(map['status']),
      note: (map['note'] as String? ?? '').trim(),
      updatedByUid: (map['updatedByUid'] as String? ?? '').trim(),
      at: parseFirestoreDate(map['at']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'status': status.value,
      'note': note.trim(),
      'updatedByUid': updatedByUid,
      'at': (at ?? DateTime.now()).toIso8601String(),
    };
  }
}

class BazaarOrder {
  const BazaarOrder({
    required this.orderId,
    required this.customerUid,
    required this.customerName,
    required this.customerPhone,
    required this.shopId,
    required this.shopName,
    this.deliveryAreaId = 'naurangia',
    this.deliveryAreaName = 'Naurangia',
    required this.deliveryAddress,
    this.landmark = '',
    this.deliverySlot = '',
    this.deliveryNote = '',
    required this.items,
    required this.subtotalAmount,
    this.totalSavings = 0,
    this.deliveryFee = 0,
    required this.totalAmount,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    this.upiTransactionRef = '',
    this.estimatedDeliveryMinutes = 45,
    this.deliveryBoyId,
    this.deliveryBoyName,
    this.deliveryBoyPhone,
    this.acceptedAt,
    this.deliveredAt,
    this.statusHistory = const <OrderStatusEvent>[],
    this.createdAt,
    this.updatedAt,
  });

  final String orderId;
  final String customerUid;
  final String customerName;
  final String customerPhone;
  final String shopId;
  final String shopName;
  final String deliveryAreaId;
  final String deliveryAreaName;
  final String deliveryAddress;
  final String landmark;
  final String deliverySlot;
  final String deliveryNote;
  final List<OrderItem> items;
  final double subtotalAmount;
  final double totalSavings;
  final double deliveryFee;
  final double totalAmount;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final PaymentStatus paymentStatus;
  final String upiTransactionRef;
  final int estimatedDeliveryMinutes;
  final String? deliveryBoyId;
  final String? deliveryBoyName;
  final String? deliveryBoyPhone;
  final DateTime? acceptedAt;
  final DateTime? deliveredAt;
  final List<OrderStatusEvent> statusHistory;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get totalItemCount =>
      items.fold<int>(0, (total, item) => total + item.quantity);

  factory BazaarOrder.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final rawItems = (map['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(OrderItem.fromMap)
        .toList();
    final rawHistory =
        (map['statusHistory'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(OrderStatusEvent.fromMap)
            .toList();

    return BazaarOrder(
      orderId: (map['orderId'] as String?)?.trim().isNotEmpty == true
          ? (map['orderId'] as String).trim()
          : (documentId ?? ''),
      customerUid: (map['customerUid'] as String? ?? '').trim(),
      customerName: (map['customerName'] as String? ?? '').trim(),
      customerPhone: (map['customerPhone'] as String? ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      shopName: (map['shopName'] as String? ?? '').trim(),
      deliveryAreaId:
          (map['deliveryAreaId'] as String? ?? 'naurangia').trim().isEmpty
              ? 'naurangia'
              : (map['deliveryAreaId'] as String).trim(),
      deliveryAreaName:
          (map['deliveryAreaName'] as String? ?? 'Naurangia').trim().isEmpty
              ? 'Naurangia'
              : (map['deliveryAreaName'] as String).trim(),
      deliveryAddress: (map['deliveryAddress'] as String? ?? '').trim(),
      landmark: (map['landmark'] as String? ?? '').trim(),
      deliverySlot: (map['deliverySlot'] as String? ?? '').trim(),
      deliveryNote: (map['deliveryNote'] as String? ?? '').trim(),
      items: rawItems,
      subtotalAmount: parseDouble(map['subtotalAmount'], fallback: 0),
      totalSavings: parseDouble(map['totalSavings'], fallback: 0),
      deliveryFee: parseDouble(map['deliveryFee'], fallback: 0),
      totalAmount: parseDouble(map['totalAmount'], fallback: 0),
      status: OrderStatus.fromString(map['status']),
      paymentMethod: PaymentMethod.fromString(map['paymentMethod']),
      paymentStatus: PaymentStatus.fromString(map['paymentStatus']),
      upiTransactionRef: (map['upiTransactionRef'] as String? ?? '').trim(),
      estimatedDeliveryMinutes:
          parseInt(map['estimatedDeliveryMinutes'], fallback: 45),
      deliveryBoyId: (map['deliveryBoyId'] as String?)?.trim().isNotEmpty == true
          ? (map['deliveryBoyId'] as String).trim()
          : null,
      deliveryBoyName:
          (map['deliveryBoyName'] as String?)?.trim().isNotEmpty == true
              ? (map['deliveryBoyName'] as String).trim()
              : null,
      deliveryBoyPhone:
          (map['deliveryBoyPhone'] as String?)?.trim().isNotEmpty == true
              ? (map['deliveryBoyPhone'] as String).trim()
              : null,
      acceptedAt: parseFirestoreDate(map['acceptedAt']),
      deliveredAt: parseFirestoreDate(map['deliveredAt']),
      statusHistory: rawHistory,
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory BazaarOrder.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return BazaarOrder.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'orderId': orderId,
      'customerUid': customerUid,
      'customerName': customerName.trim(),
      'customerPhone': customerPhone.trim(),
      'shopId': shopId,
      'shopName': shopName.trim(),
      'deliveryAreaId': deliveryAreaId.trim(),
      'deliveryAreaName': deliveryAreaName.trim(),
      'deliveryAddress': deliveryAddress.trim(),
      if (landmark.trim().isNotEmpty) 'landmark': landmark.trim(),
      if (deliverySlot.trim().isNotEmpty) 'deliverySlot': deliverySlot.trim(),
      'deliveryNote': deliveryNote.trim(),
      'items': items.map((i) => i.toMap()).toList(),
      'subtotalAmount': subtotalAmount,
      'totalSavings': totalSavings,
      'deliveryFee': deliveryFee,
      'totalAmount': totalAmount,
      'status': status.value,
      'paymentMethod': paymentMethod.value,
      'paymentStatus': paymentStatus.value,
      'upiTransactionRef': upiTransactionRef.trim(),
      'estimatedDeliveryMinutes': estimatedDeliveryMinutes,
      'deliveryBoyId': deliveryBoyId,
      'statusHistory': statusHistory.map((e) => e.toMap()).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  BazaarOrder copyWith({
    OrderStatus? status,
    PaymentStatus? paymentStatus,
    String? upiTransactionRef,
    String? deliveryBoyId,
    String? deliveryBoyName,
    String? deliveryBoyPhone,
    DateTime? acceptedAt,
    DateTime? deliveredAt,
    List<OrderStatusEvent>? statusHistory,
  }) {
    return BazaarOrder(
      orderId: orderId,
      customerUid: customerUid,
      customerName: customerName,
      customerPhone: customerPhone,
      shopId: shopId,
      shopName: shopName,
      deliveryAreaId: deliveryAreaId,
      deliveryAreaName: deliveryAreaName,
      deliveryAddress: deliveryAddress,
      landmark: landmark,
      deliverySlot: deliverySlot,
      deliveryNote: deliveryNote,
      items: items,
      subtotalAmount: subtotalAmount,
      totalSavings: totalSavings,
      deliveryFee: deliveryFee,
      totalAmount: totalAmount,
      status: status ?? this.status,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      upiTransactionRef: upiTransactionRef ?? this.upiTransactionRef,
      estimatedDeliveryMinutes: estimatedDeliveryMinutes,
      deliveryBoyId: deliveryBoyId ?? this.deliveryBoyId,
      deliveryBoyName: deliveryBoyName ?? this.deliveryBoyName,
      deliveryBoyPhone: deliveryBoyPhone ?? this.deliveryBoyPhone,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      statusHistory: statusHistory ?? this.statusHistory,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class PaymentRecord {
  const PaymentRecord({
    required this.paymentId,
    required this.orderId,
    required this.customerUid,
    required this.shopId,
    required this.amount,
    required this.method,
    required this.status,
    this.upiTransactionRef = '',
    this.proofImageUrl = '',
    this.createdAt,
    this.updatedAt,
  });

  final String paymentId;
  final String orderId;
  final String customerUid;
  final String shopId;
  final double amount;
  final PaymentMethod method;
  final PaymentStatus status;
  final String upiTransactionRef;
  final String proofImageUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory PaymentRecord.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    return PaymentRecord(
      paymentId: (map['paymentId'] as String?)?.trim().isNotEmpty == true
          ? (map['paymentId'] as String).trim()
          : (documentId ?? ''),
      orderId: (map['orderId'] as String? ?? '').trim(),
      customerUid: (map['customerUid'] as String? ?? '').trim(),
      shopId: (map['shopId'] as String? ?? '').trim(),
      amount: parseDouble(map['amount'], fallback: 0),
      method: PaymentMethod.fromString(map['method']),
      status: PaymentStatus.fromString(map['status']),
      upiTransactionRef: (map['upiTransactionRef'] as String? ?? '').trim(),
      proofImageUrl: (map['proofImageUrl'] as String? ?? '').trim(),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory PaymentRecord.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return PaymentRecord.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'paymentId': paymentId,
      'orderId': orderId,
      'customerUid': customerUid,
      'shopId': shopId,
      'amount': amount,
      'method': method.value,
      'status': status.value,
      'upiTransactionRef': upiTransactionRef.trim(),
      'proofImageUrl': proofImageUrl.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
