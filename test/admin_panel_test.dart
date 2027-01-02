import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/admin/admin_shell_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  const superAdmin = AppUser(
    uid: 'admin-1',
    email: 'viveksingh02026@gmail.com',
    displayName: 'Super Admin',
    phone: '9876543200',
    role: UserRole.superAdmin,
    shopId: null,
    isActive: true,
    verificationStatus: VerificationStatus.approved,
  );

  testWidgets(
      'AdminShellScreen displays live KPIs, charts, approves sellers/products, manages areas & banners cleanly on desktop',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository(
      initialProfile: superAdmin,
      initialUsers: [superAdmin],
    );
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Verma Kirana',
        ownerName: 'Rajesh Verma',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Naurangia Chauraha',
        areaId: 'naurangia',
        areaName: 'Naurangia',
        isOpen: true,
        isApproved: true,
        isActive: true,
        verificationStatus: VerificationStatus.approved,
      ),
      const Shop(
        shopId: 'shop-pending',
        name: 'Mohan Electronics',
        ownerName: 'Mohan Lal',
        phone: '9876543222',
        whatsapp: '9876543222',
        address: 'Baluar Road',
        areaId: 'baluar',
        areaName: 'Baluar',
        isOpen: true,
        isApproved: false,
        isActive: true,
        sellerUid: 'seller-pending',
        verificationStatus: VerificationStatus.pending,
      ),
    ]);
    final fakeCategories = FakeCategoryRepository([
      const MarketCategory(
        categoryId: 'cat-1',
        nameEn: 'Grocery',
        nameHi: 'किराना',
        iconKey: 'grocery',
        sortOrder: 1,
        isActive: true,
      ),
    ]);
    final fakeProducts = FakeProductRepository([
      const Product(
        productId: 'p-1',
        shopId: 'shop-1',
        name: 'Fortune Oil',
        brand: 'Fortune',
        categoryId: 'cat-1',
        price: 155,
        mrp: 180,
        quantity: 1,
        unit: 'L',
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
        approvalStatus: ProductApprovalStatus.pending,
      ),
    ]);
    final fakeAreas = FakeAreaRepository();
    final fakeBanners = FakeBannerRepository();
    final fakeOrders = FakeOrderRepository(
      initialOrders: [
        BazaarOrder(
          orderId: 'ord-1',
          customerUid: 'cust-1',
          customerName: 'Suman',
          customerPhone: '9876543211',
          shopId: 'shop-1',
          shopName: 'Verma Kirana',
          deliveryAreaId: 'naurangia',
          deliveryAreaName: 'Naurangia',
          deliveryAddress: 'Chauraha',
          status: OrderStatus.delivered,
          paymentMethod: PaymentMethod.cod,
          paymentStatus: PaymentStatus.paid,
          items: const <OrderItem>[],
          subtotalAmount: 310,
          totalAmount: 310,
          createdAt: DateTime.now(),
        ),
      ],
    );
    final fakeTickets = FakeSupportTicketRepository([
      SupportTicket(
        ticketId: 'tkt-1',
        requesterUid: 'cust-1',
        requesterRole: UserRole.customer,
        requesterName: 'Suman',
        requesterPhone: '9876543211',
        subject: 'Order ETA',
        message: 'When will order reach?',
        createdAt: DateTime.now(),
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          categoryRepositoryProvider.overrideWithValue(fakeCategories),
          productRepositoryProvider.overrideWithValue(fakeProducts),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
          areaRepositoryProvider.overrideWithValue(fakeAreas),
          bannerRepositoryProvider.overrideWithValue(fakeBanners),
          orderRepositoryProvider.overrideWithValue(fakeOrders),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          supportTicketRepositoryProvider.overrideWithValue(fakeTickets),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(superAdmin)),
        ],
        child: const MaterialApp(home: AdminShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Dashboard overview & real data KPIs + Charts.
    expect(find.text('System Online'), findsOneWidget);
    expect(find.text('Total Shops'), findsOneWidget);
    expect(find.text('Total Products'), findsOneWidget);
    expect(find.text('Total Orders'), findsOneWidget);
    expect(find.text('Total Revenue'), findsOneWidget);
    expect(find.text('Sales Overview (Last 7 Days)'), findsOneWidget);
    expect(find.text('Top Categories'), findsOneWidget);
    expect(find.text('Pending Approvals (2)'), findsOneWidget);

    // 1. Manage Sellers -> Approve pending shop.
    await tester.tap(find.text('Manage Sellers'));
    await tester.pumpAndSettle();
    expect(find.text('Mohan Electronics'), findsOneWidget);
    await tester.tap(find.text('Approve & Activate').first);
    await tester.pumpAndSettle();
    final updatedShop = await fakeShops.watchShopById('shop-pending').first;
    expect(updatedShop?.isApproved, isTrue);

    // 2. Manage Products -> Approve pending product.
    await tester.tap(find.text('Manage Products'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve').first);
    await tester.pumpAndSettle();
    final updatedProducts = await fakeProducts.watchAllProducts().first;
    expect(updatedProducts.first.approvalStatus, ProductApprovalStatus.approved);

    // 3. Offers & Banners -> Open Upload Banner dialog.
    await tester.tap(find.text('Offers & Banners'));
    await tester.pumpAndSettle();
    expect(find.text('Upload Banner'), findsOneWidget);

    // 4. Area Management -> Verify initial 5 areas loaded.
    await tester.tap(find.text('Area Management'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Naurangia'), findsWidgets);
    expect(find.textContaining('Kushinagar'), findsWidgets);

    // 5. Orders Management & Support Tickets & Settings.
    await tester.tap(find.text('Orders Management'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Verma Kirana'), findsWidgets);

    final ticketsItem = find.text('Support Tickets');
    await Scrollable.ensureVisible(
      tester.element(ticketsItem),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(ticketsItem);
    await tester.pumpAndSettle();
    expect(find.textContaining('Order ETA'), findsOneWidget);

    final settingsItem = find.text('Settings');
    await Scrollable.ensureVisible(
      tester.element(settingsItem),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(settingsItem);
    await tester.pumpAndSettle();
    expect(find.text('Save Settings'), findsOneWidget);
  });

  testWidgets('AdminShellScreen adapts cleanly to narrow mobile viewport Drawer',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(initialProfile: superAdmin),
          ),
          shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
          categoryRepositoryProvider
              .overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider.overrideWithValue(FakeProductRepository()),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          bannerRepositoryProvider.overrideWithValue(FakeBannerRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          supportTicketRepositoryProvider
              .overrideWithValue(FakeSupportTicketRepository()),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(superAdmin)),
        ],
        child: const MaterialApp(home: AdminShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total Shops'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.text('Manage Sellers'), findsOneWidget);
    expect(find.text('Offers & Banners'), findsOneWidget);
    expect(find.text('Area Management'), findsOneWidget);
  });
}
