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
  return ref.watch(auditLogRepositoryProvider).watchAllAuditLogs();
});

final adminAreasProvider = StreamProvider<List<MarketArea>>((ref) {
  return ref.watch(areaRepositoryProvider).watchAllAreas();
});

final adminBannersProvider = StreamProvider<List<AdBanner>>((ref) {
  return ref.watch(bannerRepositoryProvider).watchAllBanners();
});

final adminOrdersProvider = StreamProvider<List<BazaarOrder>>((ref) {
  return ref.watch(orderRepositoryProvider).watchAllOrders();
});

final adminPaymentsProvider = StreamProvider<List<PaymentRecord>>((ref) {
  return ref.watch(orderRepositoryProvider).watchAllPayments();
});

final adminReviewsProvider = StreamProvider<List<Review>>((ref) {
  return ref.watch(reviewRepositoryProvider).watchAllReviews();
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
  return ref.watch(bazaarFeedRepositoryProvider).watchAllFeedItems();
});

