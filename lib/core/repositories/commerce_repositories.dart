import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/services/media_sync_service.dart';
import 'package:naurangia_bazaar/core/utils/firestore_error_logger.dart';

class FirestoreAreaRepository implements AreaRepository {
  FirestoreAreaRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _areas =>
      _firestore.collection('areas');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  static List<MarketArea> get builtInDefaultAreas => AppConfig.defaultAreas
      .asMap()
      .entries
      .map(
        (e) => MarketArea(
          areaId: e.value.id,
          nameEn: e.value.en,
          nameHi: e.value.hi,
          deliveryMinutes: e.value.eta,
          sortOrder: e.key,
          isActive: true,
        ),
      )
      .toList();

  @override
  Stream<List<MarketArea>> watchActiveAreas() {
    return _areas
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .snapshots()
        .map((snap) => snap.docs.map(MarketArea.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'areas',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<MarketArea>> watchAllAreas() {
    return _areas
        .orderBy('sortOrder')
        .snapshots()
        .map((snap) => snap.docs.map(MarketArea.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'areas',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> saveArea({
    required String adminUid,
    required MarketArea area,
    required bool isNew,
  }) async {
    try {
      final docRef = area.areaId.trim().isEmpty
          ? _areas.doc()
          : _areas.doc(area.areaId.trim());
      final toSave = MarketArea(
        areaId: docRef.id,
        nameEn: area.nameEn,
        nameHi: area.nameHi,
        pinCode: area.pinCode,
        deliveryMinutes: area.deliveryMinutes,
        sortOrder: area.sortOrder,
        isActive: area.isActive,
        bannerEnabled: area.bannerEnabled,
        deliveryEnabled: area.deliveryEnabled,
        ordersEnabled: area.ordersEnabled,
        customNotice: area.customNotice,
      );
      final batch = _firestore.batch();
      if (isNew) {
        batch.set(docRef, toSave.toCreateFirestoreMap());
      } else {
        batch.update(docRef, toSave.toUpdateFirestoreMap());
      }
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: isNew ? 'area_create' : 'area_update',
          entityType: 'area',
          entityId: docRef.id,
          summary: '${isNew ? "Created" : "Updated"} area ${area.nameEn}',
          newValue: 'active=${area.isActive}, eta=${area.deliveryMinutes}m',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'areas',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> updateAreaOverride({
    required AppUser actor,
    required MarketArea area,
    required bool bannerEnabled,
    required bool deliveryEnabled,
    required bool ordersEnabled,
    required String customNotice,
  }) async {
    try {
      final cleanNotice = customNotice.trim();
      final batch = _firestore.batch();
      batch.update(_areas.doc(area.areaId), <String, dynamic>{
        'bannerEnabled': bannerEnabled,
        'deliveryEnabled': deliveryEnabled,
        'ordersEnabled': ordersEnabled,
        'customNotice': cleanNotice,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actor.uid,
          actorRole: actor.role,
          action: 'area_override_update',
          entityType: 'area',
          entityId: area.areaId,
          summary:
              'Updated area overrides for ${area.nameEn} (banners=$bannerEnabled, delivery=$deliveryEnabled, orders=$ordersEnabled)',
          newValue:
              'banners=$bannerEnabled, delivery=$deliveryEnabled, orders=$ordersEnabled',
          assignedAreas: actor.assignedAreas,
          changedKeys: const <String>[
            'bannerEnabled',
            'deliveryEnabled',
            'ordersEnabled',
            'customNotice',
          ],
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'areas/${area.areaId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> deleteArea({
    required String adminUid,
    required MarketArea area,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_areas.doc(area.areaId));
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'area_delete',
          entityType: 'area',
          entityId: area.areaId,
          summary: 'Deleted area ${area.nameEn}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'areas/${area.areaId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> seedDefaultAreasIfEmpty(String adminUid) async {
    final snap = await _areas.limit(1).get();
    if (snap.docs.isNotEmpty) return;
    final batch = _firestore.batch();
    for (final area in builtInDefaultAreas) {
      batch.set(_areas.doc(area.areaId), area.toCreateFirestoreMap());
    }
    await batch.commit();
  }
}

class FirestoreBannerRepository implements BannerRepository {
  FirestoreBannerRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    MediaSyncService? mediaSync,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance,
        _mediaSync = mediaSync ??
            MediaSyncService(firestore: firestore ?? AppConfig.getFirestore());

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final MediaSyncService _mediaSync;

  CollectionReference<Map<String, dynamic>> get _banners =>
      _firestore.collection('banners');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<AdBanner>> watchActiveBanners() {
    return _banners
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(AdBanner.fromDocument)
              .where((b) => b.isCurrentlyScheduled())
              .toList(),
        )
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'banners',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<AdBanner>> watchAllBanners() {
    return _banners
        .orderBy('sortOrder')
        .snapshots()
        .map((snap) => snap.docs.map(AdBanner.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'banners',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<AdBanner>> watchBannersByAreas(List<String> areaIds) {
    final clean = areaIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(10)
        .toList();
    if (clean.isEmpty) {
      return Stream<List<AdBanner>>.value(const <AdBanner>[]);
    }
    return _banners
        .where('areaId', whereIn: clean)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(AdBanner.fromDocument).toList();
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return list;
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'banners(areaId in $clean)',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> saveBanner({
    required String adminUid,
    required AdBanner banner,
    required bool isNew,
  }) async {
    try {
      final docRef = banner.bannerId.trim().isEmpty
          ? _banners.doc()
          : _banners.doc(banner.bannerId.trim());
      final toSave = AdBanner(
        bannerId: docRef.id,
        title: banner.title,
        titleHi: banner.titleHi,
        subtitle: banner.subtitle,
        subtitleHi: banner.subtitleHi,
        badgeText: banner.badgeText,
        imageUrl: banner.imageUrl,
        targetType: banner.targetType,
        targetId: banner.targetId,
        targetLabel: banner.targetLabel,
        areaId: banner.areaId,
        sortOrder: banner.sortOrder,
        isActive: banner.isActive,
        startDate: banner.startDate,
        endDate: banner.endDate,
      );
      final batch = _firestore.batch();
      if (isNew) {
        batch.set(docRef, toSave.toCreateFirestoreMap());
      } else {
        batch.update(docRef, toSave.toUpdateFirestoreMap());
      }
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: isNew ? 'banner_create' : 'banner_update',
          entityType: 'banner',
          entityId: docRef.id,
          summary: '${isNew ? "Created" : "Updated"} banner "${banner.title}"',
          newValue: 'active=${banner.isActive}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      await _mediaSync.syncImage(
        mediaId: MediaSyncService.bannerPhotoMediaId(docRef.id, 0),
        shopId: '__admin__',
        targetType: 'banner',
        targetId: docRef.id,
        imageValue: toSave.imageUrl,
      );
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'banners',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> deleteBanner({
    required String adminUid,
    required AdBanner banner,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_banners.doc(banner.bannerId));
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'banner_delete',
          entityType: 'banner',
          entityId: banner.bannerId,
          summary: 'Deleted banner "${banner.title}"',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      await _mediaSync.softDelete(
        MediaSyncService.bannerPhotoMediaId(banner.bannerId, 0),
      );
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'banners/${banner.bannerId}',
        auth: _auth,
      );
    }
  }
}

class FirestoreOrderRepository implements OrderRepository {
  FirestoreOrderRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _firestore.collection('orders');
  CollectionReference<Map<String, dynamic>> get _payments =>
      _firestore.collection('payments');
  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<BazaarOrder>> watchCustomerOrders(String customerUid) {
    return _orders
        .where('customerUid', isEqualTo: customerUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(BazaarOrder.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'orders(customerUid=$customerUid)',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<BazaarOrder>> watchShopOrders(String shopId) {
    return _orders
        .where('shopId', isEqualTo: shopId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(BazaarOrder.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'orders(shopId=$shopId)',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<BazaarOrder>> watchAllOrders() {
    return _orders
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(BazaarOrder.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'orders',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<BazaarOrder>> watchOrdersByAreas(List<String> areaIds) {
    final clean = areaIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(10)
        .toList();
    if (clean.isEmpty) {
      return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
    }
    return _orders
        .where('deliveryAreaId', whereIn: clean)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(BazaarOrder.fromDocument).toList();
      list.sort((a, b) {
        final at = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
      return list;
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'orders(deliveryAreaId in $clean)',
        auth: _auth,
      );
    });
  }

  @override
  Stream<BazaarOrder?> watchOrderById(String orderId) {
    return _orders.doc(orderId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return BazaarOrder.fromDocument(snap);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'orders/$orderId',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<PaymentRecord>> watchAllPayments() {
    return _payments
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(PaymentRecord.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'payments',
        auth: _auth,
      );
    });
  }

  @override
  Future<List<String>> placeOrdersFromCart({
    required AppUser customer,
    required List<BasketItem> cartItems,
    required Map<String, Product> liveProductsById,
    required Map<String, Shop> liveShopsById,
    required String deliveryAreaId,
    required String deliveryAreaName,
    required String deliveryAddress,
    required String contactPhone,
    required PaymentMethod paymentMethod,
    String deliveryNote = '',
    String upiTransactionRef = '',
    String paymentProofUrl = '',
    int estimatedDeliveryMinutes = 45,
  }) async {
    if (cartItems.isEmpty) return const <String>[];

    final grouped = <String, List<BasketItem>>{};
    for (final item in cartItems) {
      grouped.putIfAbsent(item.shopId, () => <BasketItem>[]).add(item);
    }

    try {
      const maxItemsPerOrder = 2;
      final createdIds = <String>[];
      final now = DateTime.now();

      for (final entry in grouped.entries) {
        final shopId = entry.key;
        final shop = liveShopsById[shopId];
        final allShopCartItems = entry.value;

        for (var start = 0;
            start < allShopCartItems.length;
            start += maxItemsPerOrder) {
          final end = (start + maxItemsPerOrder < allShopCartItems.length)
              ? start + maxItemsPerOrder
              : allShopCartItems.length;
          final chunkCartItems = allShopCartItems.sublist(start, end);

          final batch = _firestore.batch();
          final shopItems = <OrderItem>[];
          double subtotal = 0;
          double savings = 0;

          for (final item in chunkCartItems) {
            final liveProduct = liveProductsById[item.productId];
            final unitPrice = liveProduct?.price ?? item.savedPrice;
            final mrp = liveProduct?.effectiveMrp ?? item.effectiveMrp;
            final orderItem = OrderItem(
              productId: item.productId,
              productName: liveProduct?.name ?? item.productName,
              productNameHi: liveProduct?.nameHi ?? item.productNameHi,
              brand: liveProduct?.brand ?? item.brand,
              unitLabel: liveProduct?.formattedPack ?? item.unitLabel,
              quantity: item.quantityCount,
              unitPrice: unitPrice,
              mrp: mrp,
              imageUrl: liveProduct?.imageUrl ?? item.imageUrl,
            );
            shopItems.add(orderItem);
            subtotal += orderItem.lineTotal;
            savings += orderItem.lineSavings;

            batch.delete(
              _firestore
                  .collection('users')
                  .doc(customer.uid)
                  .collection('basket')
                  .doc(item.productId),
            );
          }

          final orderRef = _orders.doc();
          final paymentStatus = paymentMethod == PaymentMethod.upi &&
                  (upiTransactionRef.trim().isNotEmpty ||
                      paymentProofUrl.trim().isNotEmpty)
              ? PaymentStatus.submitted
              : PaymentStatus.pending;

          final order = BazaarOrder(
            orderId: orderRef.id,
            customerUid: customer.uid,
            customerName: customer.displayName,
            customerPhone: contactPhone.trim(),
            shopId: shopId,
            shopName: shop?.name ?? chunkCartItems.first.shopName,
            deliveryAreaId: deliveryAreaId,
            deliveryAreaName: deliveryAreaName,
            deliveryAddress: deliveryAddress.trim(),
            deliveryNote: deliveryNote.trim(),
            items: shopItems,
            subtotalAmount: subtotal,
            totalSavings: savings,
            deliveryFee: 0,
            totalAmount: subtotal,
            status: OrderStatus.placed,
            paymentMethod: paymentMethod,
            paymentStatus: paymentStatus,
            upiTransactionRef: upiTransactionRef.trim(),
            estimatedDeliveryMinutes: estimatedDeliveryMinutes,
            statusHistory: [
              OrderStatusEvent(
                status: OrderStatus.placed,
                note: 'Order placed by customer',
                updatedByUid: customer.uid,
                at: now,
              ),
            ],
          );

          batch.set(orderRef, order.toCreateFirestoreMap());

          final payRef = _payments.doc(orderRef.id);
          batch.set(
            payRef,
            PaymentRecord(
              paymentId: orderRef.id,
              orderId: orderRef.id,
              customerUid: customer.uid,
              shopId: shopId,
              amount: subtotal,
              method: paymentMethod,
              status: paymentStatus,
              upiTransactionRef: upiTransactionRef.trim(),
              proofImageUrl: paymentProofUrl.trim(),
            ).toCreateFirestoreMap(),
          );

          if (shop?.sellerUid != null && shop!.sellerUid!.trim().isNotEmpty) {
            final notifRef = _notifications.doc();
            batch.set(
              notifRef,
              AppNotification(
                notificationId: notifRef.id,
                recipientUid: shop.sellerUid,
                recipientRole: 'seller',
                shopId: shopId,
                title: 'New Order Received (${order.totalItemCount} items)',
                body:
                    '${customer.displayName} ordered ₹${subtotal.toStringAsFixed(0)} for $deliveryAreaName.',
                type: 'order',
                relatedId: orderRef.id,
              ).toCreateFirestoreMap(),
            );
          }

          await batch.commit();
          createdIds.add(orderRef.id);
        }
      }

      return createdIds;
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'orders',
        auth: _auth,
      );
    }
  }

  @override
  Future<String> placeShoppingListOrder({
    required AppUser customer,
    required List<ShoppingListItem> items,
    required Map<String, Product> liveProductsById,
    required Map<String, Shop> liveShopsById,
    required String deliveryAreaId,
    required String deliveryAreaName,
    required String landmark,
    required String deliverySlot,
    required String contactPhone,
    required double deliveryFee,
    required PaymentMethod paymentMethod,
    int estimatedDeliveryMinutes = 45,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Shopping list cannot be empty');
    }

    try {
      String clip(String value, int maxLen) {
        final t = value.trim();
        return t.length <= maxLen ? t : t.substring(0, maxLen);
      }

      String safeOrderImage(String raw) {
        final t = raw.trim();
        if (t.isEmpty) return '';
        if ((t.startsWith('https://') || t.startsWith('http://')) &&
            t.length <= 500 &&
            !RegExp(r'\s').hasMatch(t)) {
          return t;
        }
        if (t.startsWith('data:image/') && t.length <= 140000) {
          return t;
        }
        return '';
      }

      double round2(double v) => double.parse(v.toStringAsFixed(2));

      final now = DateTime.now();
      final safeFee = deliveryFee < 0 ? 0.0 : (deliveryFee > 500 ? 500.0 : deliveryFee);

      // Group items strictly by shopId so every Firestore order doc passes
      // isValidOrderItemForShop(shopId, items[0..1]) without weakening rules.
      final groupedByShop = <String, List<ShoppingListItem>>{};
      for (final item in items) {
        final sid = item.shopId.trim().isNotEmpty
            ? item.shopId.trim()
            : AppDeliveryConfig.homeDeliveryShopId;
        groupedByShop.putIfAbsent(sid, () => <ShoppingListItem>[]).add(item);
      }

      final isMultiShop = groupedByShop.length > 1;
      final preparedOrders = <({
        String shopId,
        String shopName,
        String? sellerUid,
        List<OrderItem> items,
        double subtotal,
        double savings,
        double deliveryFee,
        double total,
      })>[];

      var shopIndex = 0;
      for (final entry in groupedByShop.entries) {
        final shopId = entry.key;
        final shopItems = entry.value;
        Shop? shop = liveShopsById[shopId];

        // For multi-shop checkouts or shops outside the currently selected area's
        // CDN cache, fetch the exact live Firestore shop doc before writing any
        // order so we never hit shopName/approval/paused mismatches mid-loop.
        if (isMultiShop || shop == null) {
          try {
            final snap = await _firestore.collection('shops').doc(shopId).get();
            if (!snap.exists) {
              throw ShopOrderCheckoutException(
                shopId: shopId,
                shopName: shopItems.first.shopName.isNotEmpty
                    ? shopItems.first.shopName
                    : shopId,
                message:
                    'Shop "${shopItems.first.shopName.isNotEmpty ? shopItems.first.shopName : shopId}" abhi available nahi hai. Kripya is shop ke items list se hatayein.',
              );
            }
            final liveShop = Shop.fromDocument(snap);
            final rawData = snap.data() ?? const <String, dynamic>{};
            if (!liveShop.isApproved ||
                !liveShop.isActive ||
                rawData['storefrontPaused'] == true) {
              throw ShopOrderCheckoutException(
                shopId: shopId,
                shopName: liveShop.name,
                message:
                    'Shop "${liveShop.name}" abhi temporarily closed/paused hai. Kripya is shop ke items list se hatayein.',
              );
            }
            shop = liveShop;
          } on ShopOrderCheckoutException {
            rethrow;
          } catch (_) {
            // Fall back to cached shop metadata if offline/read blocked.
          }
        }

        final shopName = (shop != null && shop.name.isNotEmpty)
            ? shop.name
            : (shopItems.first.shopName.trim().isNotEmpty
                ? shopItems.first.shopName.trim()
                : 'Home Delivery');

        final orderItems = <OrderItem>[];
        double subtotal = 0;
        double savings = 0;

        for (var i = 0; i < shopItems.length; i++) {
          final item = shopItems[i];
          Product? live = liveProductsById[item.productId];

          // Always verify live price/status for items[0..1] on multi-shop orders
          // or any item absent from the current area's CDN catalog cache.
          if ((isMultiShop && i < 2) || live == null) {
            try {
              final snap = await _firestore
                  .collection('products')
                  .doc(item.productId)
                  .get();
              if (snap.exists) {
                final raw = snap.data() ?? const <String, dynamic>{};
                final liveProd = Product.fromDocument(snap);
                if (liveProd.shopId != shopId) {
                  throw ShopOrderCheckoutException(
                    shopId: shopId,
                    shopName: shopName,
                    message:
                        '"${item.productName}" shop "$shopName" se match nahi karta. Kripya ise list se hata kar dobara add karein.',
                  );
                }
                if (!liveProd.isActive ||
                    raw['isModeratedBlocked'] == true ||
                    liveProd.approvalStatus != ProductApprovalStatus.approved) {
                  throw ShopOrderCheckoutException(
                    shopId: shopId,
                    shopName: shopName,
                    message:
                        'Item "${liveProd.name}" ($shopName) abhi order ke liye available nahi hai.',
                  );
                }
                live = liveProd;
              }
            } on ShopOrderCheckoutException {
              rethrow;
            } catch (_) {
              // Fall back to cached product info if read fails.
            }
          }

          final unitPrice = live?.price ?? item.unitPrice;
          if (unitPrice <= 0) {
            throw ShopOrderCheckoutException(
              shopId: shopId,
              shopName: shopName,
              message:
                  'Item "${item.productName}" ($shopName) ka price valid nahi hai. Kripya ise list se hata kar dobara try karein.',
            );
          }
          final rawMrp = live?.effectiveMrp ?? item.effectiveMrp;
          final mrp = rawMrp < unitPrice ? unitPrice : rawMrp;
          final orderItem = OrderItem(
            productId: item.productId,
            productName: clip(live?.name ?? item.productName, 140),
            productNameHi: clip(live?.nameHi ?? item.productNameHi, 140),
            brand: clip(live?.brand ?? item.brand, 80),
            unitLabel: clip(live?.formattedPack ?? item.unitLabel, 40),
            quantity: item.quantity.clamp(1, 999),
            unitPrice: unitPrice,
            mrp: mrp,
            imageUrl: safeOrderImage(
              (live?.imageUrl.trim().isNotEmpty ?? false)
                  ? live!.imageUrl
                  : item.imageUrl,
            ),
          );
          orderItems.add(orderItem);
          subtotal += orderItem.lineTotal;
          savings += orderItem.lineSavings;
        }

        // Charge the delivery fee once (on the first shop order in this checkout).
        final safeSubtotal = round2(subtotal);
        final safeSavings = round2(savings);
        final orderDeliveryFee = shopIndex == 0 ? round2(safeFee) : 0.0;
        final orderTotal = round2(safeSubtotal + orderDeliveryFee);

        preparedOrders.add((
          shopId: shopId,
          shopName: shopName,
          sellerUid: shop?.sellerUid,
          items: orderItems,
          subtotal: safeSubtotal,
          savings: safeSavings,
          deliveryFee: orderDeliveryFee,
          total: orderTotal,
        ));
        shopIndex++;
      }

      final createdOrderIds = <String>[];
      final safeCustomerName = clip(
        customer.displayName.trim().isNotEmpty
            ? customer.displayName.trim()
            : 'Customer',
        120,
      );
      final safeLandmark = clip(landmark, 200);
      final safeAddress = clip(landmark, 240);
      final safeSlot = clip(deliverySlot, 80);
      final safeAreaId = clip(
        deliveryAreaId.trim().isNotEmpty ? deliveryAreaId.trim() : 'naurangia',
        80,
      );
      final safeAreaName = clip(
        deliveryAreaName.trim().isNotEmpty ? deliveryAreaName.trim() : 'Naurangia',
        80,
      );
      final safeNote = clip('Slot: $safeSlot', 300);

      for (var idx = 0; idx < preparedOrders.length; idx++) {
        final draft = preparedOrders[idx];
        final batch = _firestore.batch();
        final orderRef = _orders.doc();

        final order = BazaarOrder(
          orderId: orderRef.id,
          customerUid: customer.uid,
          customerName: safeCustomerName,
          customerPhone: clip(contactPhone, 20),
          shopId: draft.shopId,
          shopName: draft.shopName,
          deliveryAreaId: safeAreaId,
          deliveryAreaName: safeAreaName,
          deliveryAddress: safeAddress,
          landmark: safeLandmark,
          deliverySlot: safeSlot,
          deliveryNote: safeNote,
          items: draft.items,
          subtotalAmount: draft.subtotal,
          totalSavings: draft.savings,
          deliveryFee: draft.deliveryFee,
          totalAmount: draft.total,
          status: OrderStatus.pending,
          paymentMethod: paymentMethod,
          paymentStatus: PaymentStatus.pending,
          upiTransactionRef: '',
          estimatedDeliveryMinutes: estimatedDeliveryMinutes.clamp(15, 240),
          statusHistory: [
            OrderStatusEvent(
              status: OrderStatus.pending,
              note: clip('Order placed via Shopping List ($safeSlot)', 200),
              updatedByUid: customer.uid,
              at: now,
            ),
          ],
        );

        batch.set(orderRef, order.toCreateFirestoreMap());

        final payRef = _payments.doc(orderRef.id);
        batch.set(
          payRef,
          PaymentRecord(
            paymentId: orderRef.id,
            orderId: orderRef.id,
            customerUid: customer.uid,
            shopId: draft.shopId,
            amount: draft.total,
            method: paymentMethod,
            status: PaymentStatus.pending,
          ).toCreateFirestoreMap(),
        );

        if (draft.sellerUid != null && draft.sellerUid!.trim().isNotEmpty) {
          final notifRef = _notifications.doc();
          batch.set(
            notifRef,
            AppNotification(
              notificationId: notifRef.id,
              recipientUid: draft.sellerUid,
              recipientRole: 'seller',
              shopId: draft.shopId,
              title: clip('New Order (${order.totalItemCount} items)', 120),
              body: clip(
                '$safeCustomerName ordered ₹${draft.total.toStringAsFixed(0)} for $safeAreaName ($safeSlot).',
                300,
              ),
              type: 'order',
              relatedId: orderRef.id,
            ).toCreateFirestoreMap(),
          );
        }

        try {
          await batch.commit();
          createdOrderIds.add(orderRef.id);
        } catch (err) {
          final itemSummary = draft.items
              .take(2)
              .map((i) => '${i.productName} (₹${i.unitPrice.toStringAsFixed(0)})')
              .join(', ');
          final partialNote = createdOrderIds.isNotEmpty
              ? ' Note: Pehle ${createdOrderIds.length} order(s) save ho chuke hain (#${createdOrderIds.join(", #")}).'
              : '';
          throw ShopOrderCheckoutException(
            shopId: draft.shopId,
            shopName: draft.shopName,
            createdOrderIds: List<String>.unmodifiable(createdOrderIds),
            message:
                'Shop "${draft.shopName}" (${idx + 1}/${preparedOrders.length}) ka order save nahi hua [$itemSummary].$partialNote Error: $err',
          );
        }
      }

      return createdOrderIds.first;
    } on ShopOrderCheckoutException {
      rethrow;
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'orders',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> updateOrderStatus({
    required String actorUid,
    required UserRole actorRole,
    required BazaarOrder order,
    required OrderStatus nextStatus,
    String note = '',
  }) async {
    try {
      final batch = _firestore.batch();
      final nextHistory = <OrderStatusEvent>[
        ...order.statusHistory,
        OrderStatusEvent(
          status: nextStatus,
          note: note.trim().isNotEmpty
              ? note.trim()
              : 'Status updated to ${nextStatus.value}',
          updatedByUid: actorUid,
          at: DateTime.now(),
        ),
      ];
      final updates = <String, dynamic>{
        'status': nextStatus.value,
        'statusHistory': nextHistory.map((e) => e.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (nextStatus == OrderStatus.delivered &&
          order.paymentMethod == PaymentMethod.cod &&
          order.paymentStatus != PaymentStatus.paid) {
        updates['paymentStatus'] = PaymentStatus.paid.value;
        batch.update(_payments.doc(order.orderId), <String, dynamic>{
          'status': PaymentStatus.paid.value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.update(_orders.doc(order.orderId), updates);

      final notifRef = _notifications.doc();
      batch.set(
        notifRef,
        AppNotification(
          notificationId: notifRef.id,
          recipientUid: order.customerUid,
          recipientRole: 'customer',
          shopId: order.shopId,
          title: 'Order #${order.orderId.substring(0, order.orderId.length >= 6 ? 6 : order.orderId.length)} ${nextStatus.value.replaceAll('_', ' ')}',
          body: '${order.shopName}: Your order is now ${nextStatus.value.replaceAll('_', ' ')}.',
          type: 'order',
          relatedId: order.orderId,
        ).toCreateFirestoreMap(),
      );

      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole.isAdminLevel ? actorRole : UserRole.seller,
          action: 'order_status',
          entityType: 'order',
          entityId: order.orderId,
          shopId: order.shopId,
          summary:
              'Order ${order.orderId} updated from ${order.status.value} to ${nextStatus.value}',
          previousValue: order.status.value,
          newValue: nextStatus.value,
        ).toCreateFirestoreMap(),
      );

      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'orders/${order.orderId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> updatePaymentStatus({
    required String actorUid,
    required UserRole actorRole,
    required BazaarOrder order,
    required PaymentStatus nextPaymentStatus,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(_orders.doc(order.orderId), <String, dynamic>{
        'paymentStatus': nextPaymentStatus.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(_payments.doc(order.orderId), <String, dynamic>{
        'status': nextPaymentStatus.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole.isAdminLevel ? UserRole.admin : UserRole.seller,
          action: 'payment_status',
          entityType: 'order',
          entityId: order.orderId,
          shopId: order.shopId,
          summary:
              'Payment status for order ${order.orderId} updated to ${nextPaymentStatus.value}',
          previousValue: order.paymentStatus.value,
          newValue: nextPaymentStatus.value,
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'payments/${order.orderId}',
        auth: _auth,
      );
    }
  }

  @override
  Stream<List<BazaarOrder>> watchAvailableDeliveryOrders(
    List<String> assignedAreas,
  ) {
    final normalized = assignedAreas
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
    if (normalized.isEmpty) {
      return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
    }
    final limitedAreas =
        normalized.length > 10 ? normalized.sublist(0, 10) : normalized;
    return _orders
        .where('deliveryAreaId', whereIn: limitedAreas)
        .where('deliveryBoyId', isNull: true)
        .where('status', whereIn: const ['pending', 'confirmed'])
        .snapshots()
        .map((snap) {
          final list = snap.docs.map(BazaarOrder.fromDocument).toList()
            ..sort((a, b) => (b.createdAt ?? DateTime(2000))
                .compareTo(a.createdAt ?? DateTime(2000)));
          return list;
        })
        .handleError((Object err) {
          FirestoreErrorLogger.logAndRethrow(
            err,
            FirestoreOperationType.list,
            'orders',
            auth: _auth,
          );
        });
  }

  @override
  Stream<List<BazaarOrder>> watchMyDeliveries(String deliveryBoyId) {
    final uid = deliveryBoyId.trim();
    if (uid.isEmpty) {
      return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
    }
    return _orders
        .where('deliveryBoyId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
          final list = snap.docs.map(BazaarOrder.fromDocument).toList()
            ..sort((a, b) => (b.updatedAt ?? b.createdAt ?? DateTime(2000))
                .compareTo(a.updatedAt ?? a.createdAt ?? DateTime(2000)));
          return list;
        })
        .handleError((Object err) {
          FirestoreErrorLogger.logAndRethrow(
            err,
            FirestoreOperationType.list,
            'orders',
            auth: _auth,
          );
        });
  }

  @override
  Future<void> acceptDeliveryOrder({
    required AppUser deliveryBoy,
    required String orderId,
  }) async {
    final docRef = _orders.doc(orderId);
    final name = deliveryBoy.displayName.trim().isNotEmpty
        ? deliveryBoy.displayName.trim()
        : 'Delivery Partner';
    final phone = deliveryBoy.phone.trim();

    await _firestore.runTransaction<void>((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) {
        throw const OrderAlreadyAssignedException(
          'Yeh order available nahi hai.',
        );
      }
      final data = snap.data() ?? const <String, dynamic>{};
      final existingBoy = (data['deliveryBoyId'] as String?)?.trim() ?? '';
      final status = (data['status'] as String?)?.trim().toLowerCase() ?? '';
      if (existingBoy.isNotEmpty ||
          (status != 'pending' && status != 'confirmed')) {
        throw const OrderAlreadyAssignedException(
          'Yeh order kisi aur delivery boy ne accept kar liya hai',
        );
      }
      final existingHistory =
          (data['statusHistory'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .toList();
      final nextHistory = <Map<String, dynamic>>[
        ...existingHistory,
        OrderStatusEvent(
          status: OrderStatus.assigned,
          note: 'Accepted by $name',
          updatedByUid: deliveryBoy.uid,
          at: DateTime.now(),
        ).toMap(),
      ];

      tx.update(docRef, <String, dynamic>{
        'deliveryBoyId': deliveryBoy.uid,
        'deliveryBoyName': name.length <= 120 ? name : name.substring(0, 120),
        'deliveryBoyPhone': phone.length <= 20 ? phone : phone.substring(0, 20),
        'status': OrderStatus.assigned.value,
        'acceptedAt': FieldValue.serverTimestamp(),
        'statusHistory': nextHistory,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> updateDeliveryOrderProgress({
    required AppUser deliveryBoy,
    required BazaarOrder order,
    required OrderStatus nextStatus,
    bool paymentCollected = false,
  }) async {
    try {
      final batch = _firestore.batch();
      final nextHistory = <OrderStatusEvent>[
        ...order.statusHistory,
        OrderStatusEvent(
          status: nextStatus,
          note: nextStatus == OrderStatus.delivered
              ? 'Delivered by ${deliveryBoy.displayName}'
              : 'Out for delivery',
          updatedByUid: deliveryBoy.uid,
          at: DateTime.now(),
        ),
      ];
      final updates = <String, dynamic>{
        'status': nextStatus.value,
        'statusHistory': nextHistory.map((e) => e.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (nextStatus == OrderStatus.delivered) {
        updates['deliveredAt'] = FieldValue.serverTimestamp();
        if (paymentCollected) {
          updates['paymentStatus'] = PaymentStatus.paid.value;
          batch.update(_payments.doc(order.orderId), <String, dynamic>{
            'status': PaymentStatus.paid.value,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
      batch.update(_orders.doc(order.orderId), updates);
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'orders/${order.orderId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> assignDeliveryBoyByAdmin({
    required AppUser actor,
    required BazaarOrder order,
    required AppUser deliveryBoy,
  }) async {
    try {
      final name = deliveryBoy.displayName.trim().isNotEmpty
          ? deliveryBoy.displayName.trim()
          : 'Delivery Partner';
      final clippedName = name.length <= 120 ? name : name.substring(0, 120);
      final phone = deliveryBoy.phone.trim();
      final clippedPhone = phone.length <= 20 ? phone : phone.substring(0, 20);
      final nextHistory = <OrderStatusEvent>[
        ...order.statusHistory,
        OrderStatusEvent(
          status: OrderStatus.assigned,
          note: 'Assigned to $clippedName by ${actor.displayName}',
          updatedByUid: actor.uid,
          at: DateTime.now(),
        ),
      ];
      final trimmedHistory = nextHistory.length <= 20
          ? nextHistory
          : nextHistory.sublist(nextHistory.length - 20);

      final batch = _firestore.batch();
      batch.update(_orders.doc(order.orderId), <String, dynamic>{
        'deliveryBoyId': deliveryBoy.uid,
        'deliveryBoyName': clippedName,
        'deliveryBoyPhone': clippedPhone,
        'status': OrderStatus.assigned.value,
        'acceptedAt': FieldValue.serverTimestamp(),
        'statusHistory': trimmedHistory.map((e) => e.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actor.uid,
          actorRole: actor.role.isAdminLevel ? actor.role : UserRole.admin,
          action: 'order_assign_delivery',
          entityType: 'order',
          entityId: order.orderId,
          shopId: order.shopId,
          summary:
              'Assigned order ${order.orderId} to $clippedName (${deliveryBoy.phone})',
          previousValue: order.deliveryBoyName ?? 'unassigned',
          newValue: clippedName,
        ).toCreateFirestoreMap(),
      );

      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'orders/${order.orderId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> submitUpiPaymentReference({
    required String customerUid,
    required String orderId,
    required String upiTransactionRef,
  }) async {
    final refClean = upiTransactionRef.trim();
    if (refClean.length < 6 || refClean.length > 80) {
      throw ArgumentError(
        'Kripya sahi 12-digit UTR / Reference No. dalein (kam se kam 6 characters).',
      );
    }
    try {
      final batch = _firestore.batch();
      batch.update(_orders.doc(orderId), <String, dynamic>{
        'upiTransactionRef': refClean,
        'paymentStatus': PaymentStatus.submitted.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(_payments.doc(orderId), <String, dynamic>{
        'upiTransactionRef': refClean,
        'status': PaymentStatus.submitted.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'orders/$orderId',
        auth: _auth,
      );
    }
  }
}

class FirestoreReviewRepository implements ReviewRepository {
  FirestoreReviewRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _reviews =>
      _firestore.collection('reviews');

  @override
  Stream<List<Review>> watchPublicReviews() {
    return _reviews
        .where('isVisible', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Review.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'reviews',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<Review>> watchPublicShopReviews(String shopId) {
    return _reviews
        .where('shopId', isEqualTo: shopId)
        .where('isVisible', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Review.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'reviews(shopId=$shopId)',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<Review>> watchAllReviews() {
    return _reviews
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Review.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'reviews',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> submitReview({
    required AppUser customer,
    required Shop shop,
    Product? product,
    String? orderId,
    required int rating,
    required String comment,
  }) async {
    try {
      final docRef = _reviews.doc();
      final review = Review(
        reviewId: docRef.id,
        shopId: shop.shopId,
        shopName: shop.name,
        productId: product?.productId,
        productName: product?.name ?? '',
        orderId: orderId,
        customerUid: customer.uid,
        customerName: customer.displayName,
        rating: rating.clamp(1, 5),
        comment: comment.trim(),
        isVisible: true,
      );
      await docRef.set(review.toCreateFirestoreMap());
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'reviews',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> replyToReview({
    required String sellerUid,
    required Review review,
    required String reply,
  }) async {
    try {
      await _reviews.doc(review.reviewId).update(<String, dynamic>{
        'sellerReply': reply.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'reviews/${review.reviewId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> moderateReview({
    required String adminUid,
    required Review review,
    required bool isVisible,
  }) async {
    try {
      await _reviews.doc(review.reviewId).update(<String, dynamic>{
        'isVisible': isVisible,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'reviews/${review.reviewId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> deleteReview({
    required String adminUid,
    required Review review,
  }) async {
    try {
      await _reviews.doc(review.reviewId).delete();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'reviews/${review.reviewId}',
        auth: _auth,
      );
    }
  }
}

class FirestoreNotificationRepository implements NotificationRepository {
  FirestoreNotificationRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');

  @override
  Stream<List<AppNotification>> watchUserNotifications({
    required String uid,
    required UserRole role,
    String? shopId,
  }) {
    if (role.isAdminLevel) {
      return _notifications
          .orderBy('createdAt', descending: true)
          .limit(60)
          .snapshots()
          .map((snap) => snap.docs.map(AppNotification.fromDocument).toList())
          .handleError((Object err) {
        FirestoreErrorLogger.logAndRethrow(
          err,
          FirestoreOperationType.list,
          'notifications',
          auth: _auth,
        );
      });
    }

    final queries = <Query<Map<String, dynamic>>>[
      _notifications
          .where('recipientUid', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(40),
      _notifications
          .where('recipientUid', isNull: true)
          .where('recipientRole', isEqualTo: 'all')
          .where('shopId', isNull: true)
          .orderBy('createdAt', descending: true)
          .limit(15),
      _notifications
          .where('recipientUid', isNull: true)
          .where('recipientRole', isEqualTo: role.value)
          .where('shopId', isNull: true)
          .orderBy('createdAt', descending: true)
          .limit(15),
    ];

    if (role == UserRole.seller && shopId != null && shopId.trim().isNotEmpty) {
      queries.add(
        _notifications
            .where('shopId', isEqualTo: shopId.trim())
            .where('recipientRole', isEqualTo: 'seller')
            .orderBy('createdAt', descending: true)
            .limit(30),
      );
    }

    final buckets = List<List<AppNotification>>.generate(
      queries.length,
      (_) => const <AppNotification>[],
    );
    late final StreamController<List<AppNotification>> controller;
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];

    void emitMerged() {
      if (controller.isClosed) return;
      final byId = <String, AppNotification>{};
      for (final list in buckets) {
        for (final n in list) {
          byId[n.notificationId] = n;
        }
      }
      final merged = byId.values.toList()
        ..sort((a, b) {
          final da = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final db = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return db.compareTo(da);
        });
      controller.add(merged);
    }

    controller = StreamController<List<AppNotification>>(
      onListen: () {
        for (var i = 0; i < queries.length; i++) {
          final idx = i;
          subs.add(
            queries[idx].snapshots().listen(
              (snap) {
                buckets[idx] =
                    snap.docs.map(AppNotification.fromDocument).toList();
                emitMerged();
              },
              onError: (Object err) {
                FirestoreErrorLogger.logAndRethrow(
                  err,
                  FirestoreOperationType.list,
                  'notifications',
                  auth: _auth,
                );
              },
            ),
          );
        }
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
        subs.clear();
      },
    );
    return controller.stream;
  }

  @override
  Stream<List<AppNotification>> watchAllNotifications() {
    return _notifications
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs.map(AppNotification.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'notifications',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> sendNotification({
    required String senderAdminUid,
    required String recipientRole,
    String? recipientUid,
    String? shopId,
    required String title,
    required String body,
    String type = 'promo',
  }) async {
    try {
      final docRef = _notifications.doc();
      await docRef.set(
        AppNotification(
          notificationId: docRef.id,
          recipientUid: recipientUid,
          recipientRole: recipientRole,
          shopId: shopId,
          title: title,
          body: body,
          type: type,
        ).toCreateFirestoreMap(),
      );
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'notifications',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    try {
      await _notifications.doc(notificationId).update(<String, dynamic>{
        'isRead': true,
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'notifications/$notificationId',
        auth: _auth,
      );
    }
  }
}

class FirestoreSupportTicketRepository implements SupportTicketRepository {
  FirestoreSupportTicketRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _tickets =>
      _firestore.collection('supportTickets');

  @override
  Stream<List<SupportTicket>> watchUserTickets(String uid) {
    return _tickets
        .where('requesterUid', isEqualTo: uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(SupportTicket.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'supportTickets(requesterUid=$uid)',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<SupportTicket>> watchAllTickets() {
    return _tickets
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(SupportTicket.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'supportTickets',
        auth: _auth,
      );
    });
  }

  @override
  Future<String> createTicket({
    required AppUser user,
    required String subject,
    required String message,
    String category = 'general',
  }) async {
    try {
      final docRef = _tickets.doc();
      final ticket = SupportTicket(
        ticketId: docRef.id,
        requesterUid: user.uid,
        requesterRole: user.role,
        requesterName: user.displayName,
        requesterPhone: user.phone,
        shopId: user.shopId,
        subject: subject.trim(),
        message: message.trim(),
        category: category.trim(),
        status: TicketStatus.open,
        messages: [
          TicketMessage(
            senderUid: user.uid,
            senderRole: user.role.value,
            senderName: user.displayName,
            text: message.trim(),
            sentAt: DateTime.now(),
          ),
        ],
      );
      await docRef.set(ticket.toCreateFirestoreMap());
      return docRef.id;
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'supportTickets',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> addReply({
    required SupportTicket ticket,
    required AppUser sender,
    required String text,
    TicketStatus? nextStatus,
  }) async {
    try {
      final nextMessages = <TicketMessage>[
        ...ticket.messages,
        TicketMessage(
          senderUid: sender.uid,
          senderRole: sender.role.value,
          senderName: sender.displayName,
          text: text.trim(),
          sentAt: DateTime.now(),
        ),
      ];
      final updates = <String, dynamic>{
        'messages': nextMessages.map((m) => m.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (sender.role.isAdminLevel) {
        updates['adminReply'] = text.trim();
        updates['status'] = (nextStatus ?? TicketStatus.inProgress).value;
      } else if (nextStatus != null) {
        updates['status'] = nextStatus.value;
      }
      await _tickets.doc(ticket.ticketId).update(updates);
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'supportTickets/${ticket.ticketId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> updateStatus({
    required String adminUid,
    required SupportTicket ticket,
    required TicketStatus status,
  }) async {
    try {
      await _tickets.doc(ticket.ticketId).update(<String, dynamic>{
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'supportTickets/${ticket.ticketId}',
        auth: _auth,
      );
    }
  }
}
