import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';

import 'helpers/fake_repositories.dart';

class _FakeFirebaseUser extends Fake implements User {
  _FakeFirebaseUser(this._uid, this._email);

  final String _uid;
  final String _email;

  @override
  String get uid => _uid;

  @override
  String? get email => _email;

  @override
  List<UserInfo> get providerData => const <UserInfo>[];
}

void main() {
  const shopA = Shop(
    shopId: 'shop-1',
    name: 'Sharma Kirana Store',
    nameHi: 'शर्मा किराना स्टोर',
    ownerName: 'Ramesh Sharma',
    phone: '9876543210',
    whatsapp: '9876543210',
    address: 'Main Chauraha',
    isOpen: true,
    isApproved: true,
    isActive: true,
  );

  const shopB = Shop(
    shopId: 'shop-2',
    name: 'Verma General Store',
    nameHi: 'वर्मा जनरल स्टोर',
    ownerName: 'Suresh Verma',
    phone: '9876543211',
    whatsapp: '9876543211',
    address: 'Station Road',
    isOpen: true,
    isApproved: true,
    isActive: true,
  );

  final prodOil = Product(
    productId: 'prod-oil',
    shopId: 'shop-1',
    name: 'Mustard Oil',
    nameHi: 'सरसों का तेल',
    brand: 'Fortune',
    categoryId: 'cat-1',
    price: 150,
    quantity: 1,
    unit: 'litre',
    stockStatus: StockStatus.inStock,
    imageUrl: '',
    isActive: true,
    updatedAt: DateTime.now(),
  );

  final prodDal = Product(
    productId: 'prod-dal',
    shopId: 'shop-2',
    name: 'Toor Dal',
    nameHi: 'अरहर दाल',
    brand: 'Tata',
    categoryId: 'cat-1',
    price: 165,
    quantity: 1,
    unit: 'kg',
    stockStatus: StockStatus.inStock,
    imageUrl: '',
    isActive: true,
    updatedAt: DateTime.now(),
  );

  const customerProfile = AppUser(
    uid: 'cust-1',
    email: 'ananya@gmail.com',
    displayName: 'Ananya Verma',
    phone: '9876543215',
    role: UserRole.customer,
    shopId: null,
    isActive: true,
  );

  test('UserRole.customer & BasketItem serialize and parse cleanly', () {
    expect(UserRole.tryParse('customer'), equals(UserRole.customer));
    final parsedUser = AppUser.fromMap({
      'uid': 'c1',
      'email': 'shopper@gmail.com',
      'displayName': 'Raju Kumar',
      'phone': '9999999999',
      'role': 'customer',
      'shopId': null,
      'isActive': true,
    });
    expect(parsedUser.isCustomer, isTrue);
    expect(parsedUser.isAdmin, isFalse);
    expect(parsedUser.isVerifiedSeller, isFalse);

    final item = BasketItem.fromMap({
      'productId': 'p1',
      'shopId': 's1',
      'quantityCount': 2,
      'isChecked': true,
      'note': 'Cold pressed',
      'productName': 'Mustard Oil',
      'productNameHi': 'सरसों का तेल',
      'brand': 'Fortune',
      'shopName': 'Sharma Kirana Store',
      'shopNameHi': 'शर्मा किराना स्टोर',
      'unitLabel': '1 Litre',
      'savedPrice': 150,
    });
    expect(item.quantityCount, equals(2));
    expect(item.isChecked, isTrue);
    expect(item.localizedProductName('hi'), equals('सरसों का तेल'));
  });

  testWidgets('LoginScreen allows new Customer Sign Up with validation',
      (tester) async {
    final fakeAuth = FakeAuthRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
        ],
        child: const MaterialApp(
          home: LoginScreen(initialRegister: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Customer Account'), findsOneWidget);

    await tester.ensureVisible(find.text('Create Customer Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Customer Account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Ananya Verma');
    await tester.enterText(find.byType(TextFormField).at(1), '9876543215');
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'ananya@gmail.com',
    );
    await tester.enterText(find.byType(TextFormField).at(3), 'secret123');
    await tester.enterText(find.byType(TextFormField).at(4), 'mismatch');

    await tester.ensureVisible(find.text('Create Customer Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Customer Account'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('Signed-out shopper gets login prompt when tapping Save',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          shopRepositoryProvider
              .overrideWithValue(FakeShopRepository([shopA, shopB])),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider
              .overrideWithValue(FakeProductRepository([prodOil, prodDal])),
          settingsRepositoryProvider
              .overrideWithValue(FakeSettingsRepository()),
          basketRepositoryProvider.overrideWithValue(FakeBasketRepository()),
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
      find.text('Save'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to use your Basket'), findsOneWidget);
    expect(find.text('Sign In / Create Account'), findsWidgets);
  });

  testWidgets(
      'Signed-in customer saves, increments, marks, adds note, and clears items on mobile',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository(initialProfile: customerProfile);
    final fakeBasket = FakeBasketRepository();
    final fakeUser = _FakeFirebaseUser('cust-1', 'ananya@gmail.com');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider
              .overrideWithValue(FakeShopRepository([shopA, shopB])),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider
              .overrideWithValue(FakeProductRepository([prodOil, prodDal])),
          settingsRepositoryProvider
              .overrideWithValue(FakeSettingsRepository()),
          basketRepositoryProvider.overrideWithValue(fakeBasket),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(fakeUser)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(customerProfile)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Search tab where product cards appear near top of the mobile list.
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Search'),
      ),
    );
    await tester.pumpAndSettle();

    // Save both items onto customer's Basket.
    await tester.ensureVisible(find.text('Save').first);
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(find.text('Saved to your Basket'), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(NavigationBar)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(NavigationBar)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // Increment first item quantity using the inline '+' icon.
    await tester.ensureVisible(find.byIcon(Icons.add_rounded).first);
    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();

    // Navigate to My Basket via the AppBar basket icon.
    await tester.tap(find.byIcon(Icons.shopping_basket_outlined).first);
    await tester.pumpAndSettle();

    expect(find.text('My Basket'), findsOneWidget);
    expect(find.text('Estimated Catalog Total'), findsOneWidget);
    expect(find.text('By Shop'), findsOneWidget);
    expect(find.text('WhatsApp List'), findsWidgets);

    // Add a note on the first basket item.
    await tester.scrollUntilVisible(
      find.text('Add Note'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Add Note').first),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Note').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '2 packs sealed');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('2 packs sealed'), findsOneWidget);

    // Mark the first item via its Checkbox.
    await Scrollable.ensureVisible(
      tester.element(find.byType(Checkbox).first),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Marked: 1/2'), findsOneWidget);

    // Switch to Full Checklist view, then clear the marked item.
    await tester.fling(find.byType(ListView), const Offset(0, 500), 1000);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.text('Full Checklist')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full Checklist'));
    await tester.pumpAndSettle();
    expect(find.text('Clear Marked (1)'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.text('Clear Marked (1)')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear Marked (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Marked: 0/1'), findsOneWidget);
  });
}
