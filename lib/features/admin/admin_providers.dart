import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

final adminShopsProvider = StreamProvider<List<Shop>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<Shop>>.value(const <Shop>[]);
  }
  if (user.isAreaManager) {
    return ref.watch(shopRepositoryProvider).watchShopsByAreas(user.assignedAreas);
  }
  return ref.watch(shopRepositoryProvider).watchAllShops();
});

final adminUsersProvider = StreamProvider<List<AppUser>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isSuperAdmin) {
    return Stream<List<AppUser>>.value(const <AppUser>[]);
  }
  return ref.watch(authRepositoryProvider).watchAllUsers();
});

final adminCategoriesProvider = StreamProvider<List<MarketCategory>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAllCategories();
});

final adminProductsProvider = StreamProvider<List<Product>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<Product>>.value(const <Product>[]);
  }
  if (user.isAreaManager) {
    return ref
        .watch(productRepositoryProvider)
        .watchProductsByAreas(user.assignedAreas);
  }
  return ref.watch(productRepositoryProvider).watchAllProducts();
});

final adminAuditLogsProvider = StreamProvider<List<AuditLog>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin || !user.hasPermission(AdminPermissionKeys.viewReports)) {
    return Stream<List<AuditLog>>.value(const <AuditLog>[]);
  }
  if (user.isAreaManager) {
    // Area Manager views audit logs for shops within their assigned areas.
    final areaShopIds = (ref.watch(adminShopsProvider).value ?? const <Shop>[])
        .map((s) => s.shopId)
        .toSet();
    if (areaShopIds.isEmpty) {
      return Stream<List<AuditLog>>.value(const <AuditLog>[]);
    }
    return ref.watch(auditLogRepositoryProvider).watchShopAuditLogs(areaShopIds.first);
  }
  return ref.watch(auditLogRepositoryProvider).watchAllAuditLogs();
});

final adminAreasProvider = StreamProvider<List<MarketArea>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<MarketArea>>.value(const <MarketArea>[]);
  }
  final stream = ref.watch(areaRepositoryProvider).watchAllAreas();
  if (user.isAreaManager) {
    return stream.map(
      (list) => list.where((a) => user.canAccessArea(a.areaId)).toList(),
    );
  }
  return stream;
});

final adminBannersProvider = StreamProvider<List<AdBanner>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<AdBanner>>.value(const <AdBanner>[]);
  }
  if (user.isAreaManager) {
    return ref
        .watch(bannerRepositoryProvider)
        .watchBannersByAreas(user.assignedAreas);
  }
  return ref.watch(bannerRepositoryProvider).watchAllBanners();
});

final adminOrdersProvider = StreamProvider<List<BazaarOrder>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
  }
  if (user.isAreaManager) {
    return ref
        .watch(orderRepositoryProvider)
        .watchOrdersByAreas(user.assignedAreas);
  }
  return ref.watch(orderRepositoryProvider).watchAllOrders();
});

final adminPaymentsProvider = StreamProvider<List<PaymentRecord>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin || user.isAreaManager) {
    // Area Managers do not query global payment records outside their orders.
    return Stream<List<PaymentRecord>>.value(const <PaymentRecord>[]);
  }
  return ref.watch(orderRepositoryProvider).watchAllPayments();
});

final adminReviewsProvider = StreamProvider<List<Review>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<Review>>.value(const <Review>[]);
  }
  final stream = ref.watch(reviewRepositoryProvider).watchAllReviews();
  if (user.isAreaManager) {
    final areaShopIds = (ref.watch(adminShopsProvider).value ?? const <Shop>[])
        .map((s) => s.shopId)
        .toSet();
    return stream.map(
      (list) => list.where((r) => areaShopIds.contains(r.shopId)).toList(),
    );
  }
  return stream;
});

final adminNotificationsProvider =
    StreamProvider<List<AppNotification>>((ref) {
  return ref.watch(notificationRepositoryProvider).watchAllNotifications();
});

final adminTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  return ref.watch(supportTicketRepositoryProvider).watchAllTickets();
});

final adminAllImportJobsProvider =
    StreamProvider<List<ProductImportJob>>((ref) {
  return ref.watch(aiListingRepositoryProvider).watchAllImportJobs();
});

final adminAiReviewQueueProvider =
    StreamProvider<List<ProductImportItem>>((ref) {
  return ref.watch(aiListingRepositoryProvider).watchAdminReviewQueue();
});

final adminProductAuditLogsProvider =
    StreamProvider<List<ProductAuditLogEntry>>((ref) {
  return ref.watch(aiListingRepositoryProvider).watchProductAuditLogs();
});

final adminAiConfigProvider = StreamProvider<AiRuntimeConfigModel>((ref) {
  return ref.watch(aiListingRepositoryProvider).watchAiConfig();
});

final adminAiMonthlyUsageProvider =
    StreamProvider<List<AiMonthlyUsageModel>>((ref) {
  return ref.watch(aiListingRepositoryProvider).watchMonthlyUsage();
});

final adminAllFeedItemsProvider = StreamProvider<List<BazaarFeedItem>>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  if (user == null || !user.isAdmin) {
    return Stream<List<BazaarFeedItem>>.value(const <BazaarFeedItem>[]);
  }
  final stream = ref.watch(bazaarFeedRepositoryProvider).watchAllFeedItems();
  if (user.isAreaManager) {
    return stream.map(
      (list) => list.where((f) => user.canAccessArea(f.area)).toList(),
    );
  }
  return stream;
});

