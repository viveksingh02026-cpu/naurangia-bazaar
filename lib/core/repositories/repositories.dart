import 'package:firebase_auth/firebase_auth.dart';
import 'package:naurangia_bazaar/core/models/models.dart';

class AuthActionException implements Exception {
  const AuthActionException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class PhoneOtpChallenge {
  const PhoneOtpChallenge({
    this.verificationId,
    this.webConfirmationResult,
  });

  final String? verificationId;
  final ConfirmationResult? webConfirmationResult;
}

abstract class AuthRepository {
  Stream<User?> authStateChanges();
  User? get currentFirebaseUser;
  Stream<AppUser?> watchUserProfile(String uid);
  Future<AppUser?> fetchUserProfile(String uid);
  Future<AppUser?> ensureBootstrapAdminProfile();

  Future<AppUser?> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<AppUser?> registerCustomerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    String phone = '',
    String areaId = 'naurangia',
    String areaName = 'Naurangia',
  });

  Future<AppUser> registerSellerApplication({
    required String ownerName,
    required String phone,
    String email = '',
    required String password,
    required String shopName,
    required String shopAddress,
    required String areaId,
    required String areaName,
    required String categoryId,
    required String categoryName,
    String shopPhotoUrl = '',
    List<String> verificationDocs = const <String>[],
  });

  Future<PhoneOtpChallenge> sendPhoneOtp({required String phone10});

  Future<AppUser?> completePhoneOtpSignIn({
    required PhoneOtpChallenge challenge,
    required String smsCode,
    String displayName = '',
    String areaId = 'naurangia',
    String areaName = 'Naurangia',
  });

  Future<void> sendPasswordResetEmail(String identifierOrEmail);

  Future<AppUser?> signInWithGoogle({bool createCustomerIfMissing = true});

  Future<void> updateCustomerProfile({
    required String uid,
    required String displayName,
    required String phone,
    required String areaId,
    required String areaName,
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> deleteOwnAccount({String? currentPassword});

  Future<void> signOut();

  /// Admin-only: provisions a Seller Firebase Auth account via secondary app
  /// and saves the verified role + shopId profile without storing passwords.
  Future<AppUser> createSellerAccount({
    required String adminUid,
    required String email,
    required String password,
    required String displayName,
    required String phone,
    required String shopId,
  });

  Stream<List<AppUser>> watchAllUsers();

  Future<void> updateSellerStatus({
    required String adminUid,
    required String targetUid,
    required bool isActive,
    String? reassignShopId,
  });

  /// Super Admin only: updates a user's admin role (`admin` <-> `customer`).
  Future<void> updateUserRole({
    required String superAdminUid,
    required String targetUid,
    required UserRole newRole,
    required bool isActive,
  });

  /// Super Admin only: updates hierarchical RBAC (`role`, `adminStatus`, `permissions`, `assignedAreas`).
  Future<void> updateStaffAccess({
    required AppUser actor,
    required String targetUid,
    required UserRole newRole,
    required String adminStatus,
    required Map<String, bool> permissions,
    required List<String> assignedAreas,
  });
}

abstract class ShopRepository {
  Stream<List<Shop>> watchPublicShops();
  Stream<List<Shop>> watchAllShops();
  Stream<List<Shop>> watchShopsByAreas(List<String> areaIds);
  Stream<Shop?> watchShopById(String shopId);
  Stream<ShopVerificationInfo?> watchShopVerification(String shopId);

  Future<String> createShop({
    required String adminUid,
    required Shop shop,
  });

  Future<void> updateShopByAdmin({
    required String adminUid,
    required Shop shop,
    required String action,
    required String summary,
  });

  Future<void> updateShopBySeller({
    required String sellerUid,
    required Shop shop,
  });

  Future<void> setShopApprovalAndActive({
    required String adminUid,
    required Shop shop,
    required bool isApproved,
    required bool isActive,
    VerificationStatus? verificationStatus,
    String rejectionReason = '',
  });

  Future<void> updateShopOverride({
    required AppUser actor,
    required Shop shop,
    required bool storefrontPaused,
    required List<String> disabledActions,
  });

  Future<void> deleteShop({
    required String adminUid,
    required Shop shop,
  });
}

abstract class CategoryRepository {
  Stream<List<MarketCategory>> watchActiveCategories();
  Stream<List<MarketCategory>> watchAllCategories();

  Future<void> saveCategory({
    required String adminUid,
    required MarketCategory category,
    required bool isNew,
  });

  Future<void> deleteCategory({
    required String adminUid,
    required MarketCategory category,
  });
}

abstract class ProductRepository {
  Stream<List<Product>> watchPublicProducts();
  Stream<List<Product>> watchShopProducts(String shopId);
  Stream<List<Product>> watchAllProducts();
  Stream<List<Product>> watchProductsByAreas(List<String> areaIds);
  Stream<Product?> watchProductById(String productId);

  Future<String> saveProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    Product? previous,
  });

  Future<void> quickUpdatePriceAndStock({
    required String actorUid,
    required UserRole actorRole,
    required Product previous,
    required double newPrice,
    required StockStatus newStockStatus,
    double? newMrp,
    int? newAvailableStockCount,
  });

  Future<void> toggleProductActive({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    required bool isActive,
  });

  Future<void> deleteProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
  });

  Future<void> moderateProduct({
    required String adminUid,
    required Product product,
    required bool isActive,
  });

  Future<void> reviewProductApproval({
    required String adminUid,
    required Product product,
    required ProductApprovalStatus status,
    String note = '',
    bool? isFeatured,
  });
}

abstract class SettingsRepository {
  Stream<AppSettings> watchPublicSettings();

  Future<void> updateSettings({
    required String adminUid,
    required AppSettings settings,
  });

  Future<int> migrateLegacyV1Data();
}

abstract class AuditLogRepository {
  Stream<List<AuditLog>> watchAllAuditLogs({int limit = 200});
  Stream<List<AuditLog>> watchShopAuditLogs(String shopId, {int limit = 100});
}

abstract class BasketRepository {
  Stream<List<BasketItem>> watchBasket(String uid);

  Future<void> addOrIncrementItem({
    required String uid,
    required Product product,
    required Shop? shop,
    int quantityDelta = 1,
  });

  Future<void> setQuantity({
    required String uid,
    required String productId,
    required int quantityCount,
  });

  Future<void> toggleChecked({
    required String uid,
    required String productId,
    required bool isChecked,
  });

  Future<void> setNote({
    required String uid,
    required String productId,
    required String note,
  });

  Future<void> removeItem({
    required String uid,
    required String productId,
  });

  Future<void> clearItems({
    required String uid,
    required List<String> productIds,
  });
}

abstract class AreaRepository {
  Stream<List<MarketArea>> watchActiveAreas();
  Stream<List<MarketArea>> watchAllAreas();

  Future<void> saveArea({
    required String adminUid,
    required MarketArea area,
    required bool isNew,
  });

  Future<void> updateAreaOverride({
    required AppUser actor,
    required MarketArea area,
    required bool bannerEnabled,
    required bool deliveryEnabled,
    required bool ordersEnabled,
    required String customNotice,
  });

  Future<void> deleteArea({
    required String adminUid,
    required MarketArea area,
  });

  Future<void> seedDefaultAreasIfEmpty(String adminUid);
}

abstract class BannerRepository {
  Stream<List<AdBanner>> watchActiveBanners();
  Stream<List<AdBanner>> watchAllBanners();
  Stream<List<AdBanner>> watchBannersByAreas(List<String> areaIds);

  Future<void> saveBanner({
    required String adminUid,
    required AdBanner banner,
    required bool isNew,
  });

  Future<void> deleteBanner({
    required String adminUid,
    required AdBanner banner,
  });
}

abstract class OrderRepository {
  Stream<List<BazaarOrder>> watchCustomerOrders(String customerUid);
  Stream<List<BazaarOrder>> watchShopOrders(String shopId);
  Stream<List<BazaarOrder>> watchAllOrders();
  Stream<List<BazaarOrder>> watchOrdersByAreas(List<String> areaIds);
  Stream<BazaarOrder?> watchOrderById(String orderId);
  Stream<List<PaymentRecord>> watchAllPayments();

  /// Splits cart items per shop and atomically creates Orders + PaymentRecords,
  /// clearing checked-out items from the customer's Cart (`users/{uid}/basket`).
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
  });

  /// Places a single Home Delivery Shopping List order with `status: 'pending'`,
  /// delivery fee, landmark, and selected delivery slot.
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
  });

  Future<void> updateOrderStatus({
    required String actorUid,
    required UserRole actorRole,
    required BazaarOrder order,
    required OrderStatus nextStatus,
    String note = '',
  });

  Future<void> updatePaymentStatus({
    required String actorUid,
    required UserRole actorRole,
    required BazaarOrder order,
    required PaymentStatus nextPaymentStatus,
  });

  Stream<List<BazaarOrder>> watchAvailableDeliveryOrders(
    List<String> assignedAreas,
  );

  Stream<List<BazaarOrder>> watchMyDeliveries(String deliveryBoyId);

  /// Atomically claims an unassigned `pending`/`confirmed` order via a
  /// Firestore transaction so two delivery boys cannot double-accept.
  Future<void> acceptDeliveryOrder({
    required AppUser deliveryBoy,
    required String orderId,
  });

  /// Transitions an order assigned to `deliveryBoy`:
  /// `assigned` -> `out_for_delivery` -> `delivered`.
  Future<void> updateDeliveryOrderProgress({
    required AppUser deliveryBoy,
    required BazaarOrder order,
    required OrderStatus nextStatus,
    bool paymentCollected = false,
  });

  /// Admin manually assigns or reassigns a delivery boy to an order.
  Future<void> assignDeliveryBoyByAdmin({
    required AppUser actor,
    required BazaarOrder order,
    required AppUser deliveryBoy,
  });

  /// Customer submits a 12-digit UTR / reference number for a pending UPI order.
  Future<void> submitUpiPaymentReference({
    required String customerUid,
    required String orderId,
    required String upiTransactionRef,
  });
}

/// Thrown when an order cannot be claimed because another delivery boy accepted it first.
class OrderAlreadyAssignedException implements Exception {
  const OrderAlreadyAssignedException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Thrown when a specific shop or product rejects order creation during checkout.
class ShopOrderCheckoutException implements Exception {
  const ShopOrderCheckoutException({
    required this.shopId,
    required this.shopName,
    required this.message,
    this.createdOrderIds = const <String>[],
  });

  final String shopId;
  final String shopName;
  final String message;
  final List<String> createdOrderIds;

  @override
  String toString() => message;
}

abstract class ReviewRepository {
  Stream<List<Review>> watchPublicReviews();
  Stream<List<Review>> watchPublicShopReviews(String shopId);
  Stream<List<Review>> watchAllReviews();

  Future<void> submitReview({
    required AppUser customer,
    required Shop shop,
    Product? product,
    String? orderId,
    required int rating,
    required String comment,
  });

  Future<void> replyToReview({
    required String sellerUid,
    required Review review,
    required String reply,
  });

  Future<void> moderateReview({
    required String adminUid,
    required Review review,
    required bool isVisible,
  });

  Future<void> deleteReview({
    required String adminUid,
    required Review review,
  });
}

abstract class NotificationRepository {
  Stream<List<AppNotification>> watchUserNotifications({
    required String uid,
    required UserRole role,
    String? shopId,
  });

  Stream<List<AppNotification>> watchAllNotifications();

  Future<void> sendNotification({
    required String senderAdminUid,
    required String recipientRole,
    String? recipientUid,
    String? shopId,
    required String title,
    required String body,
    String type = 'promo',
  });

  Future<void> markAsRead(String notificationId);
}

abstract class SupportTicketRepository {
  Stream<List<SupportTicket>> watchUserTickets(String uid);
  Stream<List<SupportTicket>> watchAllTickets();

  Future<String> createTicket({
    required AppUser user,
    required String subject,
    required String message,
    String category = 'general',
  });

  Future<void> addReply({
    required SupportTicket ticket,
    required AppUser sender,
    required String text,
    TicketStatus? nextStatus,
  });

  Future<void> updateStatus({
    required String adminUid,
    required SupportTicket ticket,
    required TicketStatus status,
  });
}

abstract class SpotlightRepository {
  Stream<DailySpotlight> watchDailySpotlight();

  Future<void> saveDailySpotlight({
    required String adminUid,
    required DailySpotlight spotlight,
  });
}

abstract class BazaarFeedRepository {
  Stream<List<BazaarFeedItem>> watchPublishedFeedByType(
    BazaarFeedType type, {
    int limit = 25,
  });

  Stream<List<BazaarFeedItem>> watchAllFeedItems({int limit = 100});

  Future<String> saveFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
    required bool isNew,
  });

  Future<void> deleteFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
  });
}

