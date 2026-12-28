import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/repositories/ui_controls_repository.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/features/admin/admin_shell_screen.dart';
import 'package:naurangia_bazaar/features/auth/account_status_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';

void main() {
  const superAdmin = AppUser(
    uid: 'super-1',
    email: 'viveksingh02026@gmail.com',
    displayName: 'Super Admin',
    phone: '9876543200',
    role: UserRole.superAdmin,
    shopId: null,
    isActive: true,
    adminStatus: 'active',
  );

  const subAdminLimited = AppUser(
    uid: 'sub-1',
    email: 'sub@naurangiabazaar.in',
    displayName: 'Sub Admin',
    phone: '9876543201',
    role: UserRole.subAdmin,
    shopId: null,
    isActive: true,
    adminStatus: 'active',
    permissions: <String, bool>{
      AdminPermissionKeys.approveShops: true,
      AdminPermissionKeys.approveProducts: false,
      AdminPermissionKeys.manageOrders: false,
    },
  );

  const areaMgrNaurangia = AppUser(
    uid: 'mgr-1',
    email: 'mgr.naurangia@naurangiabazaar.in',
    displayName: 'Naurangia Manager',
    phone: '9876543202',
    role: UserRole.areaManager,
    shopId: null,
    isActive: true,
    adminStatus: 'active',
    assignedAreas: <String>['naurangia'],
    permissions: <String, bool>{
      AdminPermissionKeys.approveShops: true,
      AdminPermissionKeys.manageOrders: true,
      AdminPermissionKeys.manageAreaOverrides: true,
    },
  );

  const suspendedSubAdmin = AppUser(
    uid: 'sub-suspended',
    email: 'suspended@naurangiabazaar.in',
    displayName: 'Suspended Sub',
    phone: '9876543203',
    role: UserRole.subAdmin,
    shopId: null,
    isActive: true,
    adminStatus: 'suspended',
    permissions: <String, bool>{
      AdminPermissionKeys.approveShops: true,
    },
  );

  test('Hierarchical RBAC checks enforce role, permissions, areas, suspension, and legacy admin compat', () {
    expect(superAdmin.isSuperAdmin, isTrue);
    expect(superAdmin.hasPermission(AdminPermissionKeys.manageAreas), isTrue);
    expect(superAdmin.canAccessArea('baluar'), isTrue);

    expect(subAdminLimited.isSuperAdmin, isFalse);
    expect(subAdminLimited.isSubAdmin, isTrue);
    expect(subAdminLimited.hasPermission(AdminPermissionKeys.approveShops), isTrue);
    expect(subAdminLimited.hasPermission(AdminPermissionKeys.approveProducts), isFalse);

    expect(areaMgrNaurangia.isAreaManager, isTrue);
    expect(areaMgrNaurangia.canAccessArea('naurangia'), isTrue);
    expect(areaMgrNaurangia.canAccessArea('baluar'), isFalse);

    expect(suspendedSubAdmin.isStaffSuspended, isTrue);
    expect(suspendedSubAdmin.isAdmin, isFalse);
    expect(suspendedSubAdmin.hasPermission(AdminPermissionKeys.approveShops), isFalse);

    const legacyAdmin = AppUser(
      uid: 'legacy-1',
      email: 'legacy@naurangiabazaar.in',
      displayName: 'Legacy Admin',
      phone: '9876543209',
      role: UserRole.admin,
      shopId: null,
      isActive: true,
    );
    expect(legacyAdmin.isSubAdmin, isTrue);
    expect(legacyAdmin.hasPermission(AdminPermissionKeys.approveProducts), isTrue);
    expect(legacyAdmin.isSuperAdmin, isFalse);
  });

  test('UiControlsConfig evaluates maintenance, force update semver, and area/seller overrides safely', () {
    final cfg = UiControlsConfig.defaults().copyWith(
      global: const GlobalSystemControls(
        maintenanceModeTarget: 'customers',
        forceUpdateEnabled: true,
        minAppVersion: '2.1.0',
      ),
      customer: const CustomerUiControls(
        enableCod: false,
        showDefaultHeroBanner: false,
        showSellerUpgradeBanner: false,
        sellerUpgradeBannerTitle: 'Grow Online Today',
        sellerUpgradeBannerSubtitle: 'Zero listing cost',
      ),
      overrides: const OverridesControls(
        frozenShopIds: ['shop-frozen'],
        areaOverrides: {
          'baluar': AreaUiOverride(bannerEnabled: false, ordersEnabled: false),
        },
      ),
    );

    expect(cfg.global.isMaintenanceBlockedForRole(isSeller: false, isAdmin: false), isTrue);
    expect(cfg.global.isMaintenanceBlockedForRole(isSeller: true, isAdmin: false), isFalse);
    expect(cfg.global.isMaintenanceBlockedForRole(isSeller: false, isAdmin: true), isFalse);

    expect(cfg.global.requiresForceUpdate('2.0.0'), isTrue);
    expect(cfg.global.requiresForceUpdate('2.1.0'), isFalse);
    expect(cfg.global.requiresForceUpdate('3.0.0'), isFalse);

    expect(cfg.isFeatureEnabled('customer.cod'), isFalse);
    expect(cfg.isFeatureEnabled('customer.hero_banner'), isFalse);
    expect(cfg.isFeatureEnabled('customer.seller_upgrade_banner'), isFalse);
    final roundTrip = UiControlsConfig.fromMap(cfg.toJsonMap());
    expect(roundTrip.customer.showDefaultHeroBanner, isFalse);
    expect(roundTrip.customer.showSellerUpgradeBanner, isFalse);
    expect(roundTrip.customer.sellerUpgradeBannerTitle, 'Grow Online Today');
    expect(roundTrip.customer.sellerUpgradeBannerSubtitle, 'Zero listing cost');
    expect(cfg.isFeatureEnabled('customer.banners', areaId: 'naurangia'), isTrue);
    expect(cfg.isFeatureEnabled('customer.banners', areaId: 'baluar'), isFalse);
    expect(cfg.isFeatureEnabled('seller.orders', shopId: 'shop-frozen'), isFalse);
    expect(cfg.isFeatureEnabled('seller.orders', shopId: 'shop-active'), isTrue);
  });

  test('FakeAuthRepository updateStaffAccess blocks Super Admin self-lockout and updates RBAC cleanly', () async {
    final repo = FakeAuthRepository(
      initialProfile: superAdmin,
      initialUsers: [superAdmin, subAdminLimited],
    );

    await expectLater(
      repo.updateStaffAccess(
        actor: superAdmin,
        targetUid: superAdmin.uid,
        newRole: UserRole.customer,
        adminStatus: 'active',
        permissions: const {},
        assignedAreas: const [],
      ),
      throwsA(isA<AuthActionException>()),
    );

    await repo.updateStaffAccess(
      actor: superAdmin,
      targetUid: subAdminLimited.uid,
      newRole: UserRole.areaManager,
      adminStatus: 'active',
      permissions: const {AdminPermissionKeys.approveShops: true},
      assignedAreas: const ['naurangia'],
    );
  });

  test('FirestoreUiControlsRepository offline/CDN mode falls back cleanly with 0 Firestore reads', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final repo = FirestoreUiControlsRepository(
      useCdnCatalog: true,
      cdnBaseUrl: '',
    );
    final cfg = await repo.fetchUiControls();
    expect(cfg.configVersion, 1);
    expect(cfg.global.maintenanceModeTarget, 'none');
    expect(cfg.customer.enableCartCheckout, isTrue);
  });

  testWidgets('AdminShellScreen hides unauthorized tabs for limited Sub-Admin and Area Manager', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository(
      initialProfile: subAdminLimited,
      initialUsers: [superAdmin, subAdminLimited],
    );
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 's-nau',
        name: 'Naurangia Shop',
        ownerName: 'Ram',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Chauraha',
        areaId: 'naurangia',
        areaName: 'Naurangia',
        isOpen: true,
        isApproved: true,
        isActive: true,
      ),
      const Shop(
        shopId: 's-bal',
        name: 'Baluar Shop',
        ownerName: 'Shyam',
        phone: '9876543211',
        whatsapp: '9876543211',
        address: 'Baluar',
        areaId: 'baluar',
        areaName: 'Baluar',
        isOpen: true,
        isApproved: true,
        isActive: true,
      ),
    ]);

    Widget buildScopedAdmin(AppUser activeUser) => ProviderScope(
          overrides: [
            firebaseAuthStateProvider
                .overrideWith((_) => Stream<User?>.value(null)),
            currentUserProfileProvider
                .overrideWith((_) => Stream<AppUser?>.value(activeUser)),
            authRepositoryProvider.overrideWithValue(fakeAuth),
            shopRepositoryProvider.overrideWithValue(fakeShops),
            categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
            productRepositoryProvider.overrideWithValue(FakeProductRepository()),
            settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
            orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
            areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
            bannerRepositoryProvider.overrideWithValue(FakeBannerRepository()),
            reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
            supportTicketRepositoryProvider
                .overrideWithValue(FakeSupportTicketRepository()),
            notificationRepositoryProvider
                .overrideWithValue(FakeNotificationRepository()),
            auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
            aiListingRepositoryProvider
                .overrideWithValue(FakeAiListingRepository()),
            spotlightRepositoryProvider
                .overrideWithValue(FakeSpotlightRepository()),
            bazaarFeedRepositoryProvider
                .overrideWithValue(FakeBazaarFeedRepository()),
            uiControlsRepositoryProvider
                .overrideWithValue(FakeUiControlsRepository()),
          ],
          child: const MaterialApp(home: AdminShellScreen()),
        );

    // 1. Sub-Admin sees Dashboard and Manage Sellers, NOT Settings or Control Center.
    await tester.pumpWidget(
      KeyedSubtree(
        key: const ValueKey('sub_admin_scope'),
        child: buildScopedAdmin(subAdminLimited),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Manage Sellers'), findsOneWidget);
    expect(find.text('Control Center'), findsNothing);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Manage Products'), findsNothing);

    // 2. Area Manager sees scoped shops only (Naurangia Shop, not Baluar Shop) when opening Manage Sellers.
    await tester.pumpWidget(
      KeyedSubtree(
        key: const ValueKey('area_mgr_scope'),
        child: buildScopedAdmin(areaMgrNaurangia),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Area Mgr (naurangia)'), findsOneWidget);
    await tester.tap(find.text('Manage Sellers'));
    await tester.pumpAndSettle();
    expect(find.text('Naurangia Shop'), findsOneWidget);
    expect(find.text('Baluar Shop'), findsNothing);
  });

  testWidgets('Suspended staff account renders suspended status in AccountStatusScreen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthStateProvider.overrideWith((_) => Stream<User?>.value(null)),
          currentUserProfileProvider.overrideWith((_) => Stream<AppUser?>.value(suspendedSubAdmin)),
          publicSettingsProvider.overrideWith((_) => Stream<AppSettings>.value(const AppSettings())),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
        ],
        child: const MaterialApp(home: AccountStatusScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Account Suspended'), findsOneWidget);
    expect(find.textContaining('suspended by the Super Admin'), findsOneWidget);
  });

  testWidgets('FeatureGate hides child when featureKey is disabled and renders fallback/notice', (tester) async {
    final disabledControls = UiControlsConfig.defaults().copyWith(
      customer: const CustomerUiControls(showSpotlight: false),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uiControlsProvider.overrideWith((_) async => disabledControls),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: FeatureGate(
              featureKey: 'customer.spotlight',
              showDisabledNotice: true,
              disabledNoticeOverride: 'Spotlight disabled by Super Admin',
              child: Text('Spotlight Content'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Spotlight Content'), findsNothing);
    expect(find.text('Spotlight disabled by Super Admin'), findsOneWidget);
  });
}
