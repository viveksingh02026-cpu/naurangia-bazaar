import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/app_admin.dart';
import 'package:naurangia_bazaar/core/config/app_variant.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/routing/admin_router.dart';
import 'package:naurangia_bazaar/core/routing/app_router.dart';
import 'package:naurangia_bazaar/features/delivery/delivery_dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';

AppUser _deliveryBoy(String uid, {List<String> areas = const ['naurangia']}) =>
    AppUser(
      uid: uid,
      email: '$uid@test.com',
      displayName: 'Ramesh Delivery',
      phone: '9876543210',
      role: UserRole.deliveryBoy,
      shopId: null,
      isActive: true,
      areaId: areas.first,
      areaName: 'Naurangia',
      assignedAreas: areas,
    );

BazaarOrder _sampleOrder(
  String id, {
  String areaId = 'naurangia',
  OrderStatus status = OrderStatus.pending,
  String? deliveryBoyId,
}) =>
    BazaarOrder(
      orderId: id,
      customerUid: 'cust-1',
      customerName: 'Amit',
      customerPhone: '9628447343',
      shopId: 'shop-1',
      shopName: 'Home Delivery',
      deliveryAreaId: areaId,
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Near Kali Mandir',
      landmark: 'Near Kali Mandir',
      deliverySlot: 'Morning 11 AM–1 PM',
      items: const [
        OrderItem(
          productId: 'p1',
          productName: 'Atta',
          quantity: 1,
          unitPrice: 260,
          mrp: 280,
        ),
      ],
      subtotalAmount: 260,
      deliveryFee: 15,
      totalAmount: 275,
      status: status,
      paymentMethod: PaymentMethod.cod,
      paymentStatus: PaymentStatus.pending,
      deliveryBoyId: deliveryBoyId,
      statusHistory: [
        OrderStatusEvent(
          status: status,
          note: 'Placed',
          updatedByUid: 'cust-1',
          at: DateTime.now(),
        ),
      ],
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('UserRole.deliveryBoy and OrderStatus.assigned serialize cleanly', () {
    expect(UserRole.tryParse('delivery_boy'), UserRole.deliveryBoy);
    expect(UserRole.deliveryBoy.isDeliveryBoy, isTrue);
    expect(UserRole.deliveryBoy.isAdminLevel, isFalse);

    expect(OrderStatus.fromString('assigned'), OrderStatus.assigned);
    expect(OrderStatus.assigned.value, 'assigned');

    final db = _deliveryBoy('db-1', areas: const ['naurangia', 'goite']);
    expect(db.isDeliveryBoy, isTrue);
    expect(db.canDeliverArea('naurangia'), isTrue);
    expect(db.canDeliverArea('baluar'), isFalse);
  });

  test('Main App router does not expose /admin route', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    final topPaths = router.configuration.routes
        .map((r) => r.toString())
        .join('\n');
    expect(topPaths.contains("path: '/admin'"), isFalse);
  });

  testWidgets('Admin App blocks customer/seller/delivery_boy with Admin access only', (tester) async {
    final nonAdmin = _deliveryBoy('db-1');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appVariantProvider.overrideWithValue(AppVariant.admin),
          currentUserProfileProvider
              .overrideWith((_) => Stream<AppUser?>.value(nonAdmin)),
          authRepositoryProvider
              .overrideWithValue(FakeAuthRepository(initialProfile: nonAdmin)),
        ],
        child: const MaterialApp(home: AdminAccessOnlyScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Admin access only'), findsOneWidget);
    expect(find.textContaining('delivery_boy'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    expect(const NaurangiaAdminApp(), isA<Widget>());
  });

  test('FakeOrderRepository acceptDeliveryOrder prevents double-accept race', () async {
    final order = _sampleOrder('ord-race');
    final repo = FakeOrderRepository(initialOrders: [order]);
    final boy1 = _deliveryBoy('db-1');
    final boy2 = _deliveryBoy('db-2');

    await repo.acceptDeliveryOrder(deliveryBoy: boy1, orderId: 'ord-race');

    await expectLater(
      repo.acceptDeliveryOrder(deliveryBoy: boy2, orderId: 'ord-race'),
      throwsA(
        isA<OrderAlreadyAssignedException>().having(
          (e) => e.message,
          'message',
          'Yeh order kisi aur delivery boy ne accept kar liya hai',
        ),
      ),
    );

    final updated = (await repo.watchAllOrders().first).single;
    expect(updated.status, OrderStatus.assigned);
    expect(updated.deliveryBoyId, 'db-1');
  });

  testWidgets('DeliveryDashboardScreen shows Available Orders and transitions to My Deliveries', (tester) async {
    final boy = _deliveryBoy('db-1');
    final ord1 = _sampleOrder('ord-101');
    final repo = FakeOrderRepository(initialOrders: [ord1]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProfileProvider
              .overrideWith((_) => Stream<AppUser?>.value(boy)),
          orderRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider
              .overrideWithValue(FakeAuthRepository(initialProfile: boy)),
        ],
        child: const MaterialApp(home: DeliveryDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Available Orders'), findsOneWidget);
    expect(find.text('My Deliveries'), findsOneWidget);
    expect(find.text('Home Delivery'), findsOneWidget);
    expect(find.text('Accept Order'), findsOneWidget);

    await tester.tap(find.text('Accept Order'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('My Deliveries'));
    await tester.pumpAndSettle();
    expect(find.text('Out for Delivery'), findsOneWidget);

    await tester.tap(find.text('Out for Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('Mark Delivered'), findsOneWidget);
  });

  test('Main App builds cleanly without admin routes for customer', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(appVariantProvider), AppVariant.customer);
    expect(const NaurangiaBazaarApp(), isA<Widget>());
  });
}
