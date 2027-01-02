import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

import 'helpers/fake_repositories.dart';

void main() {
  Widget buildCustomerApp({
    required FakeShopRepository shopRepo,
    required FakeCategoryRepository categoryRepo,
    required FakeProductRepository productRepo,
    FakeBannerRepository? bannerRepo,
    FakeReviewRepository? reviewRepo,
  }) {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        shopRepositoryProvider.overrideWithValue(shopRepo),
        categoryRepositoryProvider.overrideWithValue(categoryRepo),
        productRepositoryProvider.overrideWithValue(productRepo),
        settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
        auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
        basketRepositoryProvider.overrideWithValue(FakeBasketRepository()),
        areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
        bannerRepositoryProvider
            .overrideWithValue(bannerRepo ?? FakeBannerRepository()),
        orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
        reviewRepositoryProvider
            .overrideWithValue(reviewRepo ?? FakeReviewRepository()),
        notificationRepositoryProvider
            .overrideWithValue(FakeNotificationRepository()),
        supportTicketRepositoryProvider
            .overrideWithValue(FakeSupportTicketRepository()),
        firebaseAuthStateProvider
            .overrideWith((ref) => Stream<User?>.value(null)),
        currentUserProfileProvider
            .overrideWith((ref) => Stream<AppUser?>.value(null)),
      ],
      child: const NaurangiaBazaarApp(),
    );
  }

  testWidgets(
      'Customer App navigates Home, Area Filter, Search, Compare, Product & Shop Details cleanly on mobile',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final shopRepo = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Verma Kirana',
        ownerName: 'Rajesh Verma',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Main Chauraha, Naurangia',
        landmark: 'Near Bus Stand',
        areaId: 'naurangia',
        areaName: 'Naurangia',
        isOpen: true,
        isApproved: true,
        isActive: true,
        verificationStatus: VerificationStatus.approved,
      ),
      const Shop(
        shopId: 'shop-2',
        name: 'Gupta General Store',
        ownerName: 'Anil Gupta',
        phone: '9123456780',
        whatsapp: '9123456780',
        address: 'Station Road, Baluar',
        areaId: 'baluar',
        areaName: 'Baluar',
        isOpen: true,
        isApproved: true,
        isActive: true,
        verificationStatus: VerificationStatus.approved,
      ),
    ]);

    final categoryRepo = FakeCategoryRepository([
      const MarketCategory(
        categoryId: 'cat-1',
        nameEn: 'Grocery',
        nameHi: 'किराना',
        iconKey: 'grocery',
        sortOrder: 1,
        isActive: true,
      ),
      const MarketCategory(
        categoryId: 'cat-2',
        nameEn: 'Snacks',
        nameHi: 'नाश्ता',
        iconKey: 'general',
        sortOrder: 2,
        isActive: true,
      ),
    ]);

    final now = DateTime.now();
    final productRepo = FakeProductRepository([
      Product(
        productId: 'p-1',
        shopId: 'shop-1',
        name: 'Mustard Oil',
        nameHi: 'सरसों तेल',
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
        isFeatured: true,
        updatedAt: now,
      ),
      Product(
        productId: 'p-2',
        shopId: 'shop-2',
        name: 'Mustard Oil',
        nameHi: 'सरसों तेल',
        brand: 'Fortune',
        categoryId: 'cat-1',
        price: 142,
        mrp: 180,
        quantity: 1,
        unit: 'L',
        availableStockCount: 15,
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
        approvalStatus: ProductApprovalStatus.approved,
        isFeatured: true,
        updatedAt: now,
      ),
    ]);

    final bannerRepo = FakeBannerRepository([
      const AdBanner(
        bannerId: 'b-1',
        title: 'Naurangia Mega Savings',
        subtitle: 'Fresh deals across nearby shops',
        badgeText: 'MEGA SALE',
        sortOrder: 1,
        isActive: true,
      ),
    ]);

    final reviewRepo = FakeReviewRepository([
      Review(
        reviewId: 'rev-1',
        shopId: 'shop-1',
        shopName: 'Verma Kirana',
        customerUid: 'c-1',
        customerName: 'Rohan',
        rating: 5,
        comment: 'Genuine items and fast service!',
        createdAt: now,
      ),
    ]);

    await tester.pumpWidget(
      buildCustomerApp(
        shopRepo: shopRepo,
        categoryRepo: categoryRepo,
        productRepo: productRepo,
        bannerRepo: bannerRepo,
        reviewRepo: reviewRepo,
      ),
    );
    await tester.pumpAndSettle();

    // 1:1 Reference Header, Search, Hero Banner, Categories, Trending, Special Offer & 5 Bottom Tabs.
    expect(find.text('Naurangia'), findsWidgets);
    expect(find.text('Bazaar'), findsWidgets);
    expect(find.text('Apna Bazaar, Ab Apne Mobile Par.'), findsOneWidget);
    expect(find.text('Trending Products'), findsOneWidget);
    expect(find.text('UPGRADE YOUR SHOP'), findsNothing);
    expect(find.byTooltip('Shopping List'), findsOneWidget);
    expect(find.byTooltip('Refresh'), findsNothing);
    // Directory mode (ENABLE_ORDERS=false): legacy Cart, Add +, My Orders, Checkout stay hidden.
    expect(find.byTooltip('Cart'), findsNothing);
    expect(find.text('Add +'), findsNothing);
    expect(find.text('My Orders'), findsNothing);
    expect(find.text('Checkout'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Deals'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);

    // Filter Home by Area ('Baluar') and inspect Nearby Shops.
    await tester.scrollUntilVisible(
      find.text('Baluar'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Baluar').first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Gupta General Store'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Gupta General Store'), findsWidgets);

    // Open Compare Prices screen via Featured header action.
    await tester.scrollUntilVisible(
      find.text('Compare Prices'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Compare Prices'));
    await tester.pumpAndSettle();
    expect(find.text('₹142'), findsWidgets);

    // Switch bottom tabs: Categories -> Shop -> Account.
    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Grocery'), findsWidgets);

    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Areas').first);
    await tester.pumpAndSettle();
    expect(find.text('Verma Kirana'), findsOneWidget);

    // Open Shop Detail and verify Reviews.
    await tester.tap(find.text('Verma Kirana'));
    await tester.pumpAndSettle();
    expect(find.text('Genuine items and fast service!'), findsOneWidget);
    expect(find.textContaining('Call:'), findsWidgets);
    expect(find.text('WhatsApp'), findsWidgets);

    // Open Product Detail from Shop Details and verify Add + & Price comparison.
    await tester.scrollUntilVisible(
      find.text('Fortune Mustard Oil'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fortune Mustard Oil').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('₹155'), findsWidgets);

    // Back to root and toggle Hindi via Menu Drawer.
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Delivery In'), findsOneWidget);
    expect(find.text('Cart'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Help & Support'),
      150,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Help & Support'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('हि'),
      -150,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.text('हि'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हि'));
    await tester.pumpAndSettle();
    expect(find.text('नौरंगिया'), findsWidgets);
  });

  testWidgets('Customer App renders desktop NavigationRail layout cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      buildCustomerApp(
        shopRepo: FakeShopRepository(),
        categoryRepo: FakeCategoryRepository(),
        productRepo: FakeProductRepository(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Deals'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
  });
}
