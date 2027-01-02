import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('UserRole.customer & BasketItem serialize and parse cleanly', () {
    expect(UserRole.tryParse('customer'), UserRole.customer);
    expect(UserRole.customer.value, 'customer');

    const item = BasketItem(
      productId: 'p-10',
      shopId: 'shop-1',
      quantityCount: 3,
      isChecked: true,
      note: '2kg fresh batch',
      productName: 'Basmati Rice',
      brand: 'India Gate',
      shopName: 'Verma Kirana',
      unitLabel: '5 kg',
      savedPrice: 540,
      mrp: 600,
    );
    expect(item.savedPrice * item.quantityCount, 1620);

    final parsed =
        BasketItem.fromMap(item.toCreateFirestoreMap(), documentId: 'p-10');
    expect(parsed.productId, 'p-10');
    expect(parsed.shopId, 'shop-1');
    expect(parsed.quantityCount, 3);
    expect(parsed.isChecked, isTrue);
    expect(parsed.note, '2kg fresh batch');
    expect(parsed.savedPrice, 540);
    expect(parsed.effectiveMrp, 600);
  });

  testWidgets('LoginScreen allows new Customer Sign Up with Area & validation',
      (tester) async {
    tester.view.physicalSize = const Size(480, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          enableOrdersProvider.overrideWithValue(true),
          authRepositoryProvider.overrideWithValue(fakeAuth),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          categoryRepositoryProvider
              .overrideWithValue(FakeCategoryRepository()),
        ],
        child: const MaterialApp(
          home: LoginScreen(enablePhoneOtpOverride: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    final submitBtn = find.text('Create Customer Account');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();
    expect(find.text('Name is required'), findsOneWidget);
    expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Suman Devi');
    await tester.enterText(find.byType(TextFormField).at(1), '9876543211');
    await tester.enterText(find.byType(TextFormField).at(2), 'suman@example.com');
    await tester.enterText(find.byType(TextFormField).at(3), 'secret123');
    await tester.enterText(find.byType(TextFormField).at(4), 'secret123');

    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    final signedIn = await fakeAuth.fetchUserProfile('cust-1');
    expect(signedIn?.displayName, 'Suman Devi');
    expect(signedIn?.phone, '9876543211');
    expect(signedIn?.role, UserRole.customer);
    expect(signedIn?.areaId, 'naurangia');
  });

  testWidgets('Signed-out shopper gets login prompt when tapping Add + or Cart',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository();
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Verma Kirana',
        ownerName: 'Rajesh Verma',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Main Chauraha',
        isOpen: true,
        isApproved: true,
        isActive: true,
        verificationStatus: VerificationStatus.approved,
      ),
    ]);
    final fakeProducts = FakeProductRepository([
      const Product(
        productId: 'p-1',
        shopId: 'shop-1',
        name: 'Toor Dal',
        brand: 'Tata',
        categoryId: 'cat-1',
        price: 165,
        quantity: 1,
        unit: 'kg',
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
        approvalStatus: ProductApprovalStatus.approved,
        isFeatured: true,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          enableOrdersProvider.overrideWithValue(true),
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider.overrideWithValue(fakeProducts),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
          basketRepositoryProvider.overrideWithValue(FakeBasketRepository()),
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
              .overrideWith((ref) => Stream<AppUser?>.value(null)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('+ Add').first,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('+ Add').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add').first);
    await tester.pumpAndSettle();

    // Floating mini-bar appears locally even while signed out.
    expect(find.text('List Dekhein →'), findsOneWidget);
    expect(find.text('1 Item • ₹165'), findsOneWidget);

    await tester.tap(find.byTooltip('Shopping List'));
    await tester.pumpAndSettle();
    expect(find.text('Order ke liye ₹85 ka saman aur jodein'), findsOneWidget);
    expect(find.text('Min. Order ₹250 zaroori hai'), findsOneWidget);
  });

  testWidgets(
      'Signed-in customer adds items, edits Cart note/quantity, checks out with UPI Ref, and creates Order',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const customer = AppUser(
      uid: 'cust-1',
      email: 'm9876543211@user.naurangiabazaar.in',
      displayName: 'Suman Devi',
      phone: '9876543211',
      role: UserRole.customer,
      shopId: null,
      isActive: true,
      areaId: 'naurangia',
      areaName: 'Naurangia',
    );
    final fakeAuth = FakeAuthRepository(initialProfile: customer);
    final fakeBasket = FakeBasketRepository();
    final fakeOrders = FakeOrderRepository(linkedBasketRepo: fakeBasket);
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Verma Kirana',
        ownerName: 'Rajesh Verma',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Main Chauraha',
        upiId: 'vermakirana@okaxis',
        isOpen: true,
        isApproved: true,
        isActive: true,
        verificationStatus: VerificationStatus.approved,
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
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
        approvalStatus: ProductApprovalStatus.approved,
        isFeatured: true,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          enableOrdersProvider.overrideWithValue(true),
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider.overrideWithValue(fakeProducts),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
          basketRepositoryProvider.overrideWithValue(fakeBasket),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          bannerRepositoryProvider.overrideWithValue(FakeBannerRepository()),
          orderRepositoryProvider.overrideWithValue(fakeOrders),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          supportTicketRepositoryProvider
              .overrideWithValue(FakeSupportTicketRepository()),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(customer)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Add item from Home grid into persistent Shopping List.
    await tester.scrollUntilVisible(
      find.text('+ Add').first,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('+ Add').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add').first);
    await tester.pumpAndSettle();

    expect(find.text('1 Item • ₹155'), findsOneWidget);

    // Open Shopping List via top bar badge icon.
    await tester.tap(find.byTooltip('Shopping List'));
    await tester.pumpAndSettle();

    expect(find.text('Fortune Mustard Oil'), findsOneWidget);
    expect(find.text('Order ke liye ₹95 ka saman aur jodein'), findsOneWidget);
    expect(find.text('Min. Order ₹250 zaroori hai'), findsOneWidget);

    // Increment qty (+), verify ₹310 subtotal + ₹15 fee = ₹325 grand total.
    final plusBtn = find
        .descendant(
          of: find.byType(Card),
          matching: find.byIcon(Icons.add_rounded),
        )
        .first;
    await tester.ensureVisible(plusBtn);
    await tester.tap(plusBtn);
    await tester.pumpAndSettle();
    expect(find.text('Badhai ho! Aapka order ready hai'), findsOneWidget);
    expect(find.text('Order Now • ₹325'), findsOneWidget);

    // Navigate to 1-Page Checkout screen.
    await tester.tap(find.text('Order Now • ₹325'));
    await tester.pumpAndSettle();
    expect(find.text('Checkout'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Landmark / Mohalla / Pata *'),
      'Near Old Hospital Road, Naurangia',
    );
    final upiTile = find.text('Pay via UPI (QR / UPI App)');
    await Scrollable.ensureVisible(tester.element(upiTile), alignment: 0.4);
    await tester.pumpAndSettle();
    await tester.tap(upiTile);
    await tester.pumpAndSettle();

    final submitOrderBtn = find.text('Confirm Order • ₹325');
    await Scrollable.ensureVisible(
      tester.element(submitOrderBtn),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(submitOrderBtn);
    await tester.pumpAndSettle();

    // Order Confirmation screen displays UPI Payment step & Support buttons.
    expect(find.text('Complete UPI Payment'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('WhatsApp Support'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('WhatsApp Support'), findsOneWidget);

    final createdOrders = await fakeOrders.watchAllOrders().first;
    expect(createdOrders, hasLength(1));
    expect(createdOrders.first.status, OrderStatus.pending);
    expect(createdOrders.first.deliveryFee, 15);
    expect(createdOrders.first.totalAmount, 325);
    expect(createdOrders.first.paymentMethod, PaymentMethod.upi);
    expect(createdOrders.first.landmark, 'Near Old Hospital Road, Naurangia');
  });
}
