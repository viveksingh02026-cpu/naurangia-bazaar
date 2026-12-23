import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

import 'helpers/fake_repositories.dart';

void main() {
  final testShops = [
    const Shop(
      shopId: 'shop-1',
      name: 'Sharma Kirana Store',
      nameHi: 'शर्मा किराना स्टोर',
      ownerName: 'Ramesh Sharma',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Main Chauraha',
      landmark: 'Near Bus Stand',
      isOpen: true,
      isApproved: true,
      isActive: true,
    ),
    const Shop(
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
    ),
  ];

  final testCategories = [
    const MarketCategory(
      categoryId: 'cat-grocery',
      nameEn: 'Grocery',
      nameHi: 'किराना',
      iconKey: 'grocery',
      sortOrder: 1,
      isActive: true,
    ),
    const MarketCategory(
      categoryId: 'cat-dairy',
      nameEn: 'Dairy',
      nameHi: 'डेयरी',
      iconKey: 'dairy',
      sortOrder: 2,
      isActive: true,
    ),
  ];

  final testProducts = [
    Product(
      productId: 'p1',
      shopId: 'shop-1',
      name: 'Mustard Oil',
      nameHi: 'सरसों का तेल',
      brand: 'Fortune',
      categoryId: 'cat-grocery',
      price: 148,
      quantity: 1,
      unit: 'litre',
      stockStatus: StockStatus.inStock,
      imageUrl: '',
      isActive: true,
      updatedAt: DateTime.now(),
    ),
    Product(
      productId: 'p2',
      shopId: 'shop-2',
      name: 'Mustard Oil',
      nameHi: 'सरसों का तेल',
      brand: 'Fortune',
      categoryId: 'cat-grocery',
      price: 140,
      quantity: 1,
      unit: 'litre',
      stockStatus: StockStatus.inStock,
      imageUrl: '',
      isActive: true,
      updatedAt: DateTime.now(),
    ),
    Product(
      productId: 'p3',
      shopId: 'shop-2',
      name: 'Fresh Paneer',
      nameHi: 'ताज़ा पनीर',
      brand: 'Amul',
      categoryId: 'cat-dairy',
      price: 90,
      quantity: 200,
      unit: 'g',
      stockStatus: StockStatus.outOfStock,
      imageUrl: '',
      isActive: true,
      updatedAt: DateTime.now(),
    ),
  ];

  Widget buildTestApp() {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        shopRepositoryProvider.overrideWithValue(FakeShopRepository(testShops)),
        categoryRepositoryProvider
            .overrideWithValue(FakeCategoryRepository(testCategories)),
        productRepositoryProvider
            .overrideWithValue(FakeProductRepository(testProducts)),
        settingsRepositoryProvider.overrideWithValue(
          FakeSettingsRepository(
            const AppSettings(
              noticeBannerEn: 'Naurangia Haat open till 9 PM today!',
              noticeBannerHi: 'नौरंगिया हाट आज रात 9 बजे तक खुला है!',
            ),
          ),
        ),
        firebaseAuthStateProvider
            .overrideWith((ref) => Stream<User?>.value(null)),
        currentUserProfileProvider
            .overrideWith((ref) => Stream<AppUser?>.value(null)),
      ],
      child: const NaurangiaBazaarApp(),
    );
  }

  testWidgets(
      'Customer App navigates Home -> Search -> Compare -> Product Detail -> Shop Detail on mobile',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    // Home renders brand and notice banner above the fold.
    expect(find.text('NAURANGIA BAZAAR'), findsWidgets);
    expect(find.text('Naurangia Haat open till 9 PM today!'), findsOneWidget);

    // Scroll to verify Approved Local Shops card below the fold on mobile.
    await tester.scrollUntilVisible(
      find.text('Sharma Kirana Store'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sharma Kirana Store'), findsWidgets);

    // Toggle Hindi and verify Hindi notice & navigation labels.
    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    expect(find.text('तुलना'), findsOneWidget);

    // Switch back to English for assertions.
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    // Navigate to Compare tab.
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    expect(find.text('Fortune Mustard Oil'), findsOneWidget);
    expect(find.text('Save ₹8'), findsOneWidget);
    expect(find.text('Best Price'), findsOneWidget);

    // Navigate to Search tab and test In Stock filter.
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('Amul Fresh Paneer'), findsOneWidget);
    await tester.tap(find.text('In Stock Only'));
    await tester.pumpAndSettle();
    expect(find.text('Amul Fresh Paneer'), findsNothing);

    // Open a product detail screen and verify cross-shop offers & contact buttons.
    await tester.tap(find.text('Fortune Mustard Oil').first);
    await tester.pumpAndSettle();
    expect(find.text('Product Details'), findsOneWidget);
    expect(find.textContaining('Call:'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Compare across Naurangia shops (2)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Compare across Naurangia shops (2)'), findsOneWidget);

    // Open Shop Details from Product Detail.
    await tester.tap(find.text('Shop Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Products in this Shop'), findsOneWidget);
  });

  testWidgets('Customer App renders desktop NavigationRail layout cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    expect(find.text('Grocery (2)'), findsOneWidget);
    expect(find.text('Dairy (1)'), findsOneWidget);
  });
}
