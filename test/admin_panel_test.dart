import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/admin/admin_shell_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  const adminUser = AppUser(
    uid: 'admin-1',
    email: 'viveksingh02026@gmail.com',
    displayName: 'Market Admin',
    phone: '9876500000',
    role: UserRole.admin,
    shopId: null,
    isActive: true,
  );

  testWidgets('AdminShellScreen renders stats and manages shops and products',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository(initialProfile: adminUser);
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Sharma Kirana Store',
        ownerName: 'Ramesh Sharma',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Main Chauraha',
        isOpen: true,
        isApproved: true,
        isActive: true,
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
        productId: 'prod-1',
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
    final fakeSettings = FakeSettingsRepository();
    final fakeLogs = FakeAuditLogRepository([
      AuditLog(
        logId: 'l1',
        actorUid: 'seller-1',
        actorRole: UserRole.seller,
        action: 'price_update',
        entityType: 'product',
        entityId: 'prod-1',
        shopId: 'shop-1',
        productId: 'prod-1',
        summary: 'Fortune Mustard Oil updated to ₹145',
        previousValue: '₹150',
        newValue: '₹145',
        timestamp: DateTime.now(),
      ),
    ]);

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
              .overrideWith((ref) => Stream<AppUser?>.value(adminUser)),
        ],
        child: const MaterialApp(home: AdminShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Market Overview'), findsOneWidget);
    expect(find.text('Approved Shops'), findsOneWidget);
    expect(find.text('Fortune Mustard Oil updated to ₹145'), findsOneWidget);

    // Navigate to Shops tab and verify shop creation dialog works.
    await tester.tap(find.text('Shops'));
    await tester.pumpAndSettle();
    expect(find.text('Sharma Kirana Store'), findsOneWidget);

    await tester.tap(find.text('Add Shop'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Verma Dairy');
    await tester.enterText(find.byType(TextFormField).at(2), 'Suresh Verma');
    await tester.enterText(find.byType(TextFormField).at(3), '9876543211');
    await tester.enterText(find.byType(TextFormField).at(5), 'Station Road');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Verma Dairy'), findsOneWidget);

    // Navigate to Products tab and block a product.
    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();
    expect(find.text('Fortune Mustard Oil (1 litre)'), findsOneWidget);
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(find.text('Blocked by Admin'), findsOneWidget);
  });

  testWidgets('AdminShellScreen adapts cleanly to narrow mobile viewport',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository(initialProfile: adminUser);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
          categoryRepositoryProvider
              .overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider.overrideWithValue(FakeProductRepository()),
          settingsRepositoryProvider
              .overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider
              .overrideWithValue(FakeAuditLogRepository()),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(adminUser)),
        ],
        child: const MaterialApp(home: AdminShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Market Overview'), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });
}
