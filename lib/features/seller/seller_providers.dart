import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

final sellerShopProvider = StreamProvider.family<Shop?, String>((ref, shopId) {
  return ref.watch(shopRepositoryProvider).watchShopById(shopId);
});

final sellerProductsProvider =
    StreamProvider.family<List<Product>, String>((ref, shopId) {
  return ref.watch(productRepositoryProvider).watchShopProducts(shopId);
});

final sellerAuditLogsProvider =
    StreamProvider.family<List<AuditLog>, String>((ref, shopId) {
  return ref.watch(auditLogRepositoryProvider).watchShopAuditLogs(shopId);
});

final sellerOrdersProvider =
    StreamProvider.family<List<BazaarOrder>, String>((ref, shopId) {
  return ref.watch(orderRepositoryProvider).watchShopOrders(shopId);
});

final sellerReviewsProvider =
    StreamProvider.family<List<Review>, String>((ref, shopId) {
  return ref.watch(reviewRepositoryProvider).watchPublicShopReviews(shopId);
});
