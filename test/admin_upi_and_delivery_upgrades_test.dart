import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_dashboard_tab.dart';
import 'package:naurangia_bazaar/features/customer/screens/order_confirmation_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_checkout_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  test('ContactLauncher.buildUpiPaymentUri builds valid exact-amount UPI link', () {
    final uri = ContactLauncher.buildUpiPaymentUri(
      upiId: 'naurangiabazaar@ybl',
      payeeName: 'Naurangia Bazaar',
      amount: 660.5,
      orderId: 'NB12345',
    );
    expect(uri, isNotNull);
    expect(uri!.scheme, 'upi');
    expect(uri.host, 'pay');
    expect(uri.queryParameters['pa'], 'naurangiabazaar@ybl');
    expect(uri.queryParameters['pn'], 'Naurangia Bazaar');
    expect(uri.queryParameters['am'], '660.50');
    expect(uri.queryParameters['cu'], 'INR');
    expect(uri.queryParameters['tn'], 'Order NB12345');

    expect(
      ContactLauncher.buildUpiPaymentUri(
        upiId: 'invalid-upi',
        payeeName: 'Naurangia Bazaar',
        amount: 100,
        orderId: '1',
      ),
      isNull,
    );
  });

  test('AppSettings and GlobalSystemControls preserve admin UPI fields', () {
    final settings = AppSettings.fromMap(<String, dynamic>{
      'marketName': 'Naurangia Bazaar',
      'adminUpiId': 'shop@ybl',
      'adminUpiName': 'NB Payments',
      'adminUpiQrUrl': 'https://example.com/qr.png',
    });
    expect(settings.adminUpiId, 'shop@ybl');
    expect(settings.adminUpiName, 'NB Payments');
    expect(settings.adminUpiQrUrl, 'https://example.com/qr.png');

    final g = GlobalSystemControls.fromMap(
      GlobalSystemControls(
        adminUpiId: 'nb@okaxis',
        adminUpiName: 'Naurangia Market',
        adminUpiQrUrl: 'https://example.com/nb-qr.png',
      ).toMap(),
    );
    expect(g.adminUpiId, 'nb@okaxis');
    expect(g.adminUpiName, 'Naurangia Market');
    expect(g.adminUpiQrUrl, 'https://example.com/nb-qr.png');
  });

  test('FakeOrderRepository supports admin rider assign and customer UTR submit', () async {
    final order = BazaarOrder(
      orderId: 'ord-upi-1',
      customerUid: 'cust-1',
      customerName: 'Ravi Kumar',
      customerPhone: '9876543216',
      shopId: 'shopA',
      shopName: 'Home Delivery',
      deliveryAddress: 'Kali Mandir Road',
      items: const <OrderItem>[
        OrderItem(
          productId: 'p1',
          productName: 'Atta',
          quantity: 1,
          unitPrice: 250,
          mrp: 270,
        ),
      ],
      subtotalAmount: 250,
      deliveryFee: 15,
      totalAmount: 265,
      status: OrderStatus.pending,
      paymentMethod: PaymentMethod.upi,
      paymentStatus: PaymentStatus.pending,
    );
    final repo = FakeOrderRepository(initialOrders: <BazaarOrder>[order]);

    final admin = AppUser(
      uid: 'admin-1',
      email: 'viveksingh02026@gmail.com',
      displayName: 'Super Admin',
      phone: '9999999999',
      role: UserRole.superAdmin,
      shopId: null,
      isActive: true,
    );
    final rider = AppUser(
      uid: 'rider-1',
      email: 'rider@test.com',
      displayName: 'Vikash Rider',
      phone: '9876543288',
      role: UserRole.deliveryBoy,
      shopId: null,
      isActive: true,
      assignedAreas: const <String>['naurangia'],
    );

    await repo.submitUpiPaymentReference(
      customerUid: 'cust-1',
      orderId: 'ord-upi-1',
      upiTransactionRef: '401234567890',
    );
    await repo.assignDeliveryBoyByAdmin(
      actor: admin,
      order: order,
      deliveryBoy: rider,
    );

    final updated = await repo.watchOrderById('ord-upi-1').first;
    expect(updated, isNotNull);
    expect(updated!.upiTransactionRef, '401234567890');
    expect(updated.paymentStatus, PaymentStatus.submitted);
    expect(updated.deliveryBoyId, 'rider-1');
    expect(updated.deliveryBoyName, 'Vikash Rider');
    expect(updated.status, OrderStatus.assigned);
  });

  testWidgets('AdminDashboardTab renders 2x2 KPI grid, Quick Actions, and Live Pending Orders', (tester) async {
    int? selectedSection;
    final pendingOrder = BazaarOrder(
      orderId: 'ord-live-1',
      customerUid: 'cust-1',
      customerName: 'Ananya Verma',
      customerPhone: '9876543210',
      shopId: 'shopA',
      shopName: 'Home Delivery',
      deliveryAreaId: 'naurangia',
      deliveryAreaName: 'Naurangia',
      deliveryAddress: 'Main Road',
      items: const <OrderItem>[
        OrderItem(
          productId: 'p1',
          productName: 'Rice',
          quantity: 2,
          unitPrice: 120,
          mrp: 140,
        ),
      ],
      subtotalAmount: 240,
      deliveryFee: 15,
      totalAmount: 255,
      status: OrderStatus.pending,
      paymentMethod: PaymentMethod.upi,
      paymentStatus: PaymentStatus.submitted,
      upiTransactionRef: '401234567890',
      createdAt: DateTime.now(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          adminShopsProvider.overrideWith((ref) => Stream.value(const <Shop>[])),
          adminProductsProvider.overrideWith((ref) => Stream.value(const <Product>[])),
          adminOrdersProvider.overrideWith((ref) => Stream.value(<BazaarOrder>[pendingOrder])),
          adminCategoriesProvider.overrideWith((ref) => Stream.value(const <MarketCategory>[])),
          adminBannersProvider.overrideWith((ref) => Stream.value(const <AdBanner>[])),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AdminDashboardTab(
              onSelectSection: (id) => selectedSection = id,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Total Shops'), findsOneWidget);
    expect(find.text('Total Products'), findsOneWidget);
    expect(find.text('Total Orders'), findsOneWidget);
    expect(find.text('Total Revenue'), findsOneWidget);
    expect(find.text('Delivery Boys'), findsOneWidget);
    expect(find.text('UPI Settings'), findsOneWidget);
    expect(find.text('Approve Products'), findsOneWidget);
    expect(find.text('Live Pending Orders (1)'), findsOneWidget);
    expect(find.textContaining('Ananya Verma'), findsWidgets);

    await tester.tap(find.text('Delivery Boys'));
    await tester.pump();
    expect(selectedSection, 15);

    await tester.tap(find.text('UPI Settings'));
    await tester.pump();
    expect(selectedSection, 16);
  });

  testWidgets('OrderConfirmationScreen displays UPI QR details, exact amount, and saves UTR', (tester) async {
    final order = BazaarOrder(
      orderId: 'ord-upi-ui',
      customerUid: 'cust-1',
      customerName: 'Ravi',
      customerPhone: '9876543216',
      shopId: 'shopA',
      shopName: 'Home Delivery',
      deliveryAddress: 'Kali Mandir',
      items: const <OrderItem>[
        OrderItem(
          productId: 'p1',
          productName: 'Atta',
          quantity: 1,
          unitPrice: 250,
          mrp: 270,
        ),
      ],
      subtotalAmount: 250,
      deliveryFee: 15,
      totalAmount: 265,
      status: OrderStatus.pending,
      paymentMethod: PaymentMethod.upi,
      paymentStatus: PaymentStatus.pending,
    );
    final fakeOrders = FakeOrderRepository(initialOrders: <BazaarOrder>[order]);
    final customer = AppUser(
      uid: 'cust-1',
      email: 'ravi@test.com',
      displayName: 'Ravi',
      phone: '9876543216',
      role: UserRole.customer,
      shopId: null,
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderRepositoryProvider.overrideWithValue(fakeOrders),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(customer)),
          uiControlsProvider.overrideWith((ref) async => const UiControlsConfig()),
          publicSettingsProvider.overrideWith(
            (ref) => Stream.value(
              const AppSettings(
                adminUpiId: 'naurangiabazaar@ybl',
                adminUpiName: 'Naurangia Bazaar',
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: OrderConfirmationScreen(
            args: OrderConfirmationArgs(
              orderId: 'ord-upi-ui',
              deliverySlot: 'Morning 11 AM–1 PM',
              areaName: 'Naurangia',
              landmark: 'Kali Mandir',
              phone: '9876543216',
              grandTotal: 265,
              paymentMethod: PaymentMethod.upi,
              paymentMethodLabel: 'Pay via UPI (QR / UPI App)',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pay ₹265'), findsOneWidget);
    expect(find.text('Scan QR Code'), findsOneWidget);
    expect(find.text('Pay with UPI Apps'), findsOneWidget);
    expect(find.text('naurangiabazaar@ybl'), findsOneWidget);
    expect(find.text('PhonePe'), findsOneWidget);
    expect(find.text('GPay'), findsOneWidget);
    expect(find.text('Paytm'), findsOneWidget);
    expect(find.text('BHIM & More'), findsOneWidget);
    expect(find.text('Pay ₹265 via UPI App'), findsOneWidget);

    await tester.tap(find.text('Scan QR Code'));
    await tester.pumpAndSettle();
    expect(find.text('naurangiabazaar@ybl'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '401234567890');
    final paidBtn = find.text('I have paid');
    await Scrollable.ensureVisible(tester.element(paidBtn), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(paidBtn);
    await tester.pumpAndSettle();

    expect(
      find.text('Payment Submitted / Successful (Verification Pending)'),
      findsOneWidget,
    );
    final saved = await fakeOrders.watchOrderById('ord-upi-ui').first;
    expect(saved?.upiTransactionRef, '401234567890');
    expect(saved?.paymentStatus, PaymentStatus.submitted);
  });
}
