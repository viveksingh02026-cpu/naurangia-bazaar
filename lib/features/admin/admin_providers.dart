import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

final adminShopsProvider = StreamProvider<List<Shop>>((ref) {
  return ref.watch(shopRepositoryProvider).watchAllShops();
});

final adminUsersProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(authRepositoryProvider).watchAllUsers();
});

final adminCategoriesProvider = StreamProvider<List<MarketCategory>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAllCategories();
});

final adminProductsProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(productRepositoryProvider).watchAllProducts();
});

final adminAuditLogsProvider = StreamProvider<List<AuditLog>>((ref) {
  return ref.watch(auditLogRepositoryProvider).watchAllAuditLogs(limit: 200);
});
