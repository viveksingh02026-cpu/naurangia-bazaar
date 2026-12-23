import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/seller/seller_shell_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  const sellerUser = AppUser(
    uid: 'seller-1',
    email: 'ramesh@shop.in',
    displayName: 'Ramesh Sharma',
    phone: '9876543210',
    role: UserRole.seller,
    shopId: 'shop-1',
    isActive: true,
  );

  const shop = Shop(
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
    sellerUid: 'seller-1',
  );

  testWidgets(
      'SellerShellScreen manages products, quick price updates, stock, and shop profile',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository(initialProfile: sellerUser);
    final fakeShops = FakeShopRepository([shop]);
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
        price: 145,
        quantity: 1,
        unit: 'litre',
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
      ),
    ]);
    final fakeLogs = FakeAuditLogRepository([
      AuditLog(
        logId: 'l-1',
        actorUid: 'seller-1',
        actorRole: UserRole.seller,
        action: 'price_update',
        entityType: 'product',
        entityId: 'p-1',
        shopId: 'shop-1',
        productId: 'p-1',
        summary: 'Fortune Mustard Oil updated to ₹145',
        previousValue: '₹150',
        newValue: '₹145',
        timestamp: DateTime.now(),
      ),
    ]);
    final fakeSettings = FakeSettingsRepository(
      const AppSettings(supportPhone: '9876500000', supportWhatsapp: '9876500000'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          categoryRepositoryProvider.overrideWithValue(fakeCategories),
          productRepositoryProvider.overrideWithValue(fakeProducts),
          settingsRepositoryProvider.overrideWithValue(fakeSettings),
          auditLogRepositoryProvider.overrideWithValue(fakeLogs),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(sellerUser)),
        ],
        child: const MaterialApp(home: SellerShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fortune Mustard Oil'), findsOneWidget);

    // Quick update price.
    await tester.tap(find.text('Update Price'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '138');
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(find.textContaining('138'), findsWidgets);

    // Add new product.
    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Toor Dal');
    await tester.enterText(find.byType(TextFormField).at(2), 'Tata Sampann');
    await tester.enterText(find.byType(TextFormField).at(3), '165');
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('Tata Sampann Toor Dal'), findsOneWidget);

    // Switch to My Shop tab and verify shopkeeper details & Contact Admin.
    await tester.tap(find.text('My Shop'));
    await tester.pumpAndSettle();
    expect(find.text('Sharma Kirana Store'), findsOneWidget);
    expect(find.text('Contact Market Admin'), findsOneWidget);

    // Switch to History tab.
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Fortune Mustard Oil updated to ₹145'), findsOneWidget);
  });
}
