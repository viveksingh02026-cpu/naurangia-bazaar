import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_categories_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_list_screen.dart';
import 'package:naurangia_bazaar/features/customer/widgets/shopping_list_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Shop _makeShop(String id, String name) => Shop(
      shopId: id,
      name: name,
      ownerName: 'Owner',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Main Road',
      isOpen: true,
      isApproved: true,
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );

Product _makeProduct(
  String id,
  String shopId,
  String name,
  double price, {
  String categoryId = 'cat-grocery',
  String comparisonKey = '',
}) =>
    Product(
      productId: id,
      shopId: shopId,
      name: name,
      brand: 'Local',
      categoryId: categoryId,
      price: price,
      quantity: 1,
      unit: 'kg',
      stockStatus: StockStatus.inStock,
      imageUrl: '',
      comparisonKey: comparisonKey,
      isActive: true,
      shopPublic: true,
      approvalStatus: ProductApprovalStatus.approved,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('AppDeliveryConfig falls back cleanly when announcement is Coming Soon', () {
    const cfg = AppDeliveryConfig(announcementText: 'Coming Soon ');
    expect(cfg.minOrderAmount, 250.0);
    expect(cfg.deliveryFee, 15.0);
    expect(
      cfg.effectiveAnnouncementText,
      '₹250+ ke order par Naurangia mein Home Delivery!',
    );

    const custom = AppDeliveryConfig(
      minOrderAmount: 300,
      deliveryFee: 20,
      announcementText: 'Free delivery above ₹500!',
    );
    expect(custom.effectiveAnnouncementText, 'Free delivery above ₹500!');
  });

  test('ShoppingListNotifier adds, increments, decrements to remove, and persists', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final shop = _makeShop(AppDeliveryConfig.homeDeliveryShopId, 'Home Delivery');
    final p1 = _makeProduct('p1', shop.shopId, 'Chakki Atta', 120);

    final notifier = container.read(shoppingListProvider.notifier);
    notifier.addProduct(p1, shop);
    expect(container.read(shoppingListTotalUnitsProvider), 1);
    expect(container.read(shoppingListSubtotalProvider), 120);
    expect(container.read(shoppingListRemainingProvider), 130);
    expect(container.read(isMinOrderMetProvider), isFalse);

    notifier.increment('p1');
    notifier.increment('p1');
    expect(container.read(shoppingListTotalUnitsProvider), 3);
    expect(container.read(shoppingListSubtotalProvider), 360);
    expect(container.read(isMinOrderMetProvider), isTrue);
    expect(container.read(shoppingListGrandTotalProvider), 375);

    notifier.decrement('p1');
    notifier.decrement('p1');
    notifier.decrement('p1');
    expect(container.read(shoppingListProvider), isEmpty);
  });

  test('PriceComparisonEngine onlyMultiShop ignores duplicate items inside same shop', () {
    final hd = _makeShop(AppDeliveryConfig.homeDeliveryShopId, 'Home Delivery');
    final other = _makeShop('shop-2', 'Gupta Kirana');
    final products = [
      _makeProduct('a1', hd.shopId, 'Loose Chakki Atta', 40, comparisonKey: 'local|loose chakki atta|1|kg'),
      _makeProduct('a2', hd.shopId, 'Loose Chakki Atta', 42, comparisonKey: 'local|loose chakki atta|1|kg'),
      _makeProduct('b1', hd.shopId, 'Sugar', 44, comparisonKey: 'local|sugar|1|kg'),
      _makeProduct('b2', other.shopId, 'Sugar', 42, comparisonKey: 'local|sugar|1|kg'),
    ];

    final groups = PriceComparisonEngine.buildGroups(
      products: products,
      shopsById: {hd.shopId: hd, other.shopId: other},
      onlyMultiShop: true,
    );

    expect(groups.length, 1);
    expect(groups.first.displayName, 'Sugar');
    expect(groups.first.shopCount, 2);
  });

  testWidgets('ShoppingListScreen locks Order Now below ₹250 and unlocks at ₹250+', (tester) async {
    final shop = _makeShop(AppDeliveryConfig.homeDeliveryShopId, 'Home Delivery');
    final p1 = _makeProduct('p1', shop.shopId, 'Chakki Atta', 150);

    final container = ProviderContainer(
      overrides: [
        publicShopsProvider.overrideWith((_) => Stream.value([shop])),
        publicProductsProvider.overrideWith((_) => Stream.value([p1])),
        publicSettingsProvider.overrideWith((_) => Stream.value(const AppSettings())),
        uiControlsProvider.overrideWith((_) async => UiControlsConfig.defaults()),
      ],
    );
    addTearDown(container.dispose);

    container.read(shoppingListProvider.notifier).addProduct(p1, shop);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: ShoppingListScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order ke liye ₹100 ka saman aur jodein'), findsOneWidget);
    expect(find.text('Min. Order ₹250 zaroori hai'), findsOneWidget);

    container.read(shoppingListProvider.notifier).increment('p1');
    await tester.pumpAndSettle();

    expect(find.text('Badhai ho! Aapka order ready hai'), findsOneWidget);
    expect(find.text('Order Now • ₹315'), findsOneWidget);
  });

  testWidgets('ShoppingListFloatingBar shows count, subtotal, remaining text', (tester) async {
    final shop = _makeShop(AppDeliveryConfig.homeDeliveryShopId, 'Home Delivery');
    final p1 = _makeProduct('p1', shop.shopId, 'Sugar', 100);
    final container = ProviderContainer(
      overrides: [
        publicShopsProvider.overrideWith((_) => Stream.value([shop])),
        publicProductsProvider.overrideWith((_) => Stream.value([p1])),
        publicSettingsProvider.overrideWith((_) => Stream.value(const AppSettings())),
        uiControlsProvider.overrideWith((_) async => UiControlsConfig.defaults()),
      ],
    );
    addTearDown(container.dispose);

    container.read(shoppingListProvider.notifier).addProduct(p1, shop);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: ShoppingListFloatingBar()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 Item • ₹100'), findsOneWidget);
    expect(find.text('Order ke liye ₹150 aur jodein'), findsOneWidget);
    expect(find.text('List Dekhein →'), findsOneWidget);
  });

  testWidgets('CustomerCategoriesScreen hides 0-product categories', (tester) async {
    final shop = _makeShop('s1', 'Kirana');
    final p1 = _makeProduct('p1', shop.shopId, 'Atta', 50, categoryId: 'cat-grocery');
    const cats = [
      MarketCategory(categoryId: 'cat-grocery', nameEn: 'Grocery', nameHi: 'किराना', iconKey: 'grocery', sortOrder: 0, isActive: true),
      MarketCategory(categoryId: 'cat-empty', nameEn: 'EmptyCat', nameHi: 'खाली', iconKey: 'empty', sortOrder: 1, isActive: true),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeCategoriesProvider.overrideWith((_) => Stream.value(cats)),
          publicShopsProvider.overrideWith((_) => Stream.value([shop])),
          publicProductsProvider.overrideWith((_) => Stream.value([p1])),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CustomerCategoriesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Grocery (1)'), findsOneWidget);
    expect(find.textContaining('EmptyCat'), findsNothing);
  });
}
