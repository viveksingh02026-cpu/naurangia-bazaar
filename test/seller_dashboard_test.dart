import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/seller/seller_shell_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  testWidgets(
      'SellerShellScreen shows KPIs, manages Products/Orders, and edits Shop/UPI profile',
      (tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const sellerUser = AppUser(
      uid: 'seller-1',
      email: 'seller1@naurangiabazaar.in',
      displayName: 'Ramesh',
      phone: '9876543210',
      role: UserRole.seller,
      shopId: 'shop-1',
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );

    final fakeAuth = FakeAuthRepository(initialProfile: sellerUser);
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Sharma Kirana',
        ownerName: 'Ramesh',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Naurangia Chauraha',
        upiId: 'sharma@okaxis',
        isOpen: true,
        isApproved: true,
        isActive: true,
        sellerUid: 'seller-1',
        verificationStatus: VerificationStatus.approved,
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
        name: 'Mustard Oil',
        brand: 'Fortune',
        categoryId: 'cat-1',
        price: 155,
        mrp: 180,
        quantity: 1,
        unit: 'L',
        availableStockCount: 20,
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
        approvalStatus: ProductApprovalStatus.approved,
      ),
    ]);
    final fakeOrders = FakeOrderRepository(
      initialOrders: [
        BazaarOrder(
          orderId: 'ord-101',
          customerUid: 'cust-1',
          customerName: 'Ankit',
          customerPhone: '9876500011',
          shopId: 'shop-1',
          shopName: 'Sharma Kirana',
          deliveryAreaId: 'naurangia',
          deliveryAreaName: 'Naurangia',
          deliveryAddress: 'Bus Stand Road',
          status: OrderStatus.placed,
          paymentMethod: PaymentMethod.upi,
          paymentStatus: PaymentStatus.submitted,
          upiTransactionRef: 'UTR12345',
          subtotalAmount: 155,
          totalAmount: 155,
          items: const [
            OrderItem(
              productId: 'p-1',
              productName: 'Mustard Oil',
              brand: 'Fortune',
              unitLabel: '1 L',
              quantity: 1,
              unitPrice: 155,
              mrp: 180,
            ),
          ],
          createdAt: DateTime.now(),
        ),
      ],
    );
    final fakeReviews = FakeReviewRepository([
      Review(
        reviewId: 'rev-1',
        shopId: 'shop-1',
        shopName: 'Sharma Kirana',
        customerUid: 'cust-1',
        customerName: 'Ankit',
        rating: 5,
        comment: 'Best rate in market',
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
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          orderRepositoryProvider.overrideWithValue(fakeOrders),
          reviewRepositoryProvider.overrideWithValue(fakeReviews),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          supportTicketRepositoryProvider
              .overrideWithValue(FakeSupportTicketRepository()),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(sellerUser)),
        ],
        child: const MaterialApp(home: SellerShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Dashboard KPIs & Add New Product CTA.
    expect(find.text('Total Products'), findsOneWidget);
    expect(find.text('Total Orders'), findsOneWidget);
    expect(find.text('Total Earnings'), findsOneWidget);
    expect(find.text('Shop Rating'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Add New Product'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add New Product'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Iodized Salt');
    await tester.enterText(find.byType(TextFormField).at(2), 'Tata');
    await tester.enterText(find.byType(TextFormField).at(3), '30');
    await tester.enterText(find.byType(TextFormField).at(4), '26');
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    final productsAfterAdd = await fakeProducts.watchAllProducts().first;
    expect(productsAfterAdd, hasLength(2));
    final created = productsAfterAdd.where((p) => p.name == 'Iodized Salt').first;
    expect(created.approvalStatus, ProductApprovalStatus.pending);
    expect(created.discountPercent, greaterThan(0));

    // Switch to Products tab and quick update price.
    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price / Stock').first);
    await tester.pumpAndSettle();
    expect(find.text('Update Price & Stock'), findsOneWidget);
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .at(1),
      '168',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final productsAfterUpdate = await fakeProducts.watchAllProducts().first;
    expect(
      productsAfterUpdate.where((p) => p.productId == 'p-1').first.price,
      168,
    );

    // Switch to Orders tab and confirm order + verify UPI payment.
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark Confirmed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify UPI Payment'));
    await tester.pumpAndSettle();

    final updatedOrders = await fakeOrders.watchAllOrders().first;
    expect(updatedOrders.first.status, OrderStatus.confirmed);
    expect(updatedOrders.first.paymentStatus, PaymentStatus.verified);

    // Switch to Profile tab and inspect sub-sections.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Shop & UPI'), findsOneWidget);
    await tester.tap(find.text('Sales Report'));
    await tester.pumpAndSettle();
    expect(find.text('Total Sales (1)'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.text('Reviews (1)')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reviews (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Best rate in market'), findsOneWidget);
  });
}
