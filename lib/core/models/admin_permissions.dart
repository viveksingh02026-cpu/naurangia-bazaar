class AdminPermissionKeys {
  AdminPermissionKeys._();

  static const String approveShops = 'canApproveShops';
  static const String approveProducts = 'canApproveProducts';
  static const String manageBanners = 'canManageBanners';
  static const String manageOrders = 'canManageOrders';
  static const String moderateReviews = 'canModerateReviews';
  static const String handleSupport = 'canHandleSupport';
  static const String manageSpotlight = 'canManageSpotlight';
  static const String toggleCustomerUiSections = 'canToggleCustomerUiSections';
  static const String manageAreas = 'canManageAreas';
  static const String manageCategories = 'canManageCategories';
  static const String viewReports = 'canViewReports';
  static const String sendNotifications = 'canSendNotifications';
  static const String reviewAiImports = 'canReviewAiImports';
  static const String manageAreaOverrides = 'canManageAreaOverrides';
  static const String manageSellerOverrides = 'canManageSellerOverrides';
}

class AdminPermissionMeta {
  const AdminPermissionMeta({
    required this.key,
    required this.label,
    required this.description,
    this.forAreaManager = true,
  });

  final String key;
  final String label;
  final String description;
  final bool forAreaManager;
}

class AdminPermissionsCatalog {
  AdminPermissionsCatalog._();

  static const List<AdminPermissionMeta> all = <AdminPermissionMeta>[
    AdminPermissionMeta(
      key: AdminPermissionKeys.approveShops,
      label: 'Approve & Manage Shops / Sellers',
      description: 'Verify new sellers, approve shops, create seller logins.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.approveProducts,
      label: 'Approve & Moderate Products',
      description: 'Approve/reject seller products, block/unblock items.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageOrders,
      label: 'Manage Orders & Payments',
      description: 'Update order workflow statuses and verify UPI payments.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageBanners,
      label: 'Manage Offers & Banners',
      description: 'Create, edit, and toggle promotional banners.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageSpotlight,
      label: 'Manage Spotlight & Local Updates',
      description: 'Publish Shop/Product of the Day and local bazaar feed.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.moderateReviews,
      label: 'Moderate Reviews & Ratings',
      description: 'Hide/restore customer reviews.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.handleSupport,
      label: 'Handle Support Tickets',
      description: 'Reply to and resolve customer/seller support tickets.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageAreaOverrides,
      label: 'Manage Area UI Overrides',
      description: 'Toggle banners, delivery, and notices per area.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageSellerOverrides,
      label: 'Manage Per-Seller Overrides',
      description: 'Pause or unfreeze storefronts and seller actions.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.toggleCustomerUiSections,
      label: 'Toggle Customer UI Sections',
      description: 'Control visibility of Customer Home & checkout modules.',
      forAreaManager: false,
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageAreas,
      label: 'Manage Areas',
      description: 'Add, edit, or toggle marketplace areas.',
      forAreaManager: false,
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.manageCategories,
      label: 'Manage Categories',
      description: 'Add, edit, or remove marketplace categories.',
      forAreaManager: false,
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.viewReports,
      label: 'View Reports & Logs',
      description: 'Access analytics reports and shop/global audit logs.',
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.sendNotifications,
      label: 'Send Notifications',
      description: 'Broadcast notices to customers and sellers.',
      forAreaManager: false,
    ),
    AdminPermissionMeta(
      key: AdminPermissionKeys.reviewAiImports,
      label: 'Review AI Imports',
      description: 'Review staged AI catalog items.',
    ),
  ];

  static Map<String, bool> defaultsForSubAdmin() {
    return const <String, bool>{
      AdminPermissionKeys.approveShops: true,
      AdminPermissionKeys.approveProducts: true,
      AdminPermissionKeys.manageBanners: true,
      AdminPermissionKeys.manageOrders: true,
      AdminPermissionKeys.moderateReviews: true,
      AdminPermissionKeys.handleSupport: true,
      AdminPermissionKeys.manageSpotlight: true,
      AdminPermissionKeys.toggleCustomerUiSections: false,
      AdminPermissionKeys.manageAreas: false,
      AdminPermissionKeys.manageCategories: true,
      AdminPermissionKeys.viewReports: true,
      AdminPermissionKeys.sendNotifications: true,
      AdminPermissionKeys.reviewAiImports: true,
      AdminPermissionKeys.manageAreaOverrides: false,
      AdminPermissionKeys.manageSellerOverrides: false,
    };
  }

  static Map<String, bool> defaultsForAreaManager() {
    return const <String, bool>{
      AdminPermissionKeys.approveShops: true,
      AdminPermissionKeys.approveProducts: true,
      AdminPermissionKeys.manageBanners: true,
      AdminPermissionKeys.manageOrders: true,
      AdminPermissionKeys.moderateReviews: true,
      AdminPermissionKeys.handleSupport: true,
      AdminPermissionKeys.manageSpotlight: true,
      AdminPermissionKeys.toggleCustomerUiSections: false,
      AdminPermissionKeys.manageAreas: false,
      AdminPermissionKeys.manageCategories: false,
      AdminPermissionKeys.viewReports: true,
      AdminPermissionKeys.sendNotifications: false,
      AdminPermissionKeys.reviewAiImports: false,
      AdminPermissionKeys.manageAreaOverrides: true,
      AdminPermissionKeys.manageSellerOverrides: true,
    };
  }

  /// Backward compatibility for legacy `role: 'admin'` accounts without an explicit `permissions` map.
  static Map<String, bool> defaultsForLegacyAdmin() {
    return <String, bool>{
      for (final meta in all) meta.key: true,
    };
  }
}
