import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_variant.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/providers/checkout_preferences_provider.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/repositories/ui_controls_repository.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_upi_delivery_settings_tab.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_checkout_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';

class _FailingUiControlsRepo implements UiControlsRepository {
  @override
  Future<UiControlsConfig> fetchUiControls({
    bool forceRefresh = false,
    bool preferLiveFirestore = false,
  }) async =>
      const UiControlsConfig();

  @override
  Future<UiControlsPublishResult> saveUiControls({
    required AppUser actor,
    required UiControlsConfig nextConfig,
    required UiControlsConfig previousConfig,
    List<String> changedKeys = const <String>[],
  }) async {
    throw StateError('ui_controls permission denied');
  }

  @override
  Future<UiControlsPublishResult> resetToDefaults({
    required AppUser actor,
    required UiControlsConfig previousConfig,
  }) async {
    throw UnimplementedError();
  }
}

class _MemoryUiControlsRepo implements UiControlsRepository {
  UiControlsConfig latest = const UiControlsConfig();

  @override
  Future<UiControlsConfig> fetchUiControls({
    bool forceRefresh = false,
    bool preferLiveFirestore = false,
  }) async =>
      latest;

  @override
  Future<UiControlsPublishResult> saveUiControls({
    required AppUser actor,
    required UiControlsConfig nextConfig,
    required UiControlsConfig previousConfig,
    List<String> changedKeys = const <String>[],
  }) async {
    latest = nextConfig.copyWith(configVersion: previousConfig.configVersion + 1);
    return UiControlsPublishResult(
      config: latest,
      cdnModeEnabled: true,
      publishedAt: DateTime.now(),
    );
  }

  @override
  Future<UiControlsPublishResult> resetToDefaults({
    required AppUser actor,
    required UiControlsConfig previousConfig,
  }) async {
    latest = const UiControlsConfig();
    return UiControlsPublishResult(
      config: latest,
      cdnModeEnabled: true,
      publishedAt: DateTime.now(),
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('SavedCheckoutPreferences persists per user uid cleanly', () async {
    await CheckoutPreferencesStorage.save(
      'uid-A',
      const SavedCheckoutPreferences(
        areaId: 'naurangia',
        areaName: 'Naurangia',
        landmark: 'Kali Mandir Road',
        mobileNumber: '9876543210',
        deliverySlot: 'Evening 4 PM–6 PM',
        paymentMethod: PaymentMethod.upi,
      ),
    );
    final loaded = await CheckoutPreferencesStorage.load('uid-A');
    expect(loaded, isNotNull);
    expect(loaded!.areaId, 'naurangia');
    expect(loaded.landmark, 'Kali Mandir Road');
    expect(loaded.mobileNumber, '9876543210');
    expect(loaded.deliverySlot, 'Evening 4 PM–6 PM');
    expect(loaded.paymentMethod, PaymentMethod.upi);
  });

  testWidgets('ShoppingCheckoutScreen auto-fills saved checkout & payment details', (tester) async {
    await CheckoutPreferencesStorage.save(
      'cust-repeat',
      const SavedCheckoutPreferences(
        areaId: 'naurangia',
        areaName: 'Naurangia',
        landmark: 'Station Road, Ward 7',
        mobileNumber: '9628447343',
        deliverySlot: 'Evening 4 PM–6 PM',
        paymentMethod: PaymentMethod.upi,
      ),
    );

    const customer = AppUser(
      uid: 'cust-repeat',
      email: 'cust@test.com',
      displayName: 'Ravi Kumar',
      phone: '9000000000',
      role: UserRole.customer,
      shopId: null,
      isActive: true,
    );
    const sampleProduct = Product(
      productId: 'p-repeat',
      shopId: 'WK8PvZlS18LLiIRAGVgE',
      name: 'Atta',
      brand: 'Local',
      categoryId: 'cat-grocery',
      price: 300,
      quantity: 10,
      unit: 'kg',
      stockStatus: StockStatus.inStock,
      imageUrl: '',
      isActive: true,
      approvalStatus: ProductApprovalStatus.approved,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Stream.value(customer)),
          activeAreasProvider.overrideWith(
            (ref) => Stream.value(const <MarketArea>[
              MarketArea(areaId: 'naurangia', nameEn: 'Naurangia'),
            ]),
          ),
          publicProductsProvider.overrideWith(
            (ref) => Stream.value(const <Product>[sampleProduct]),
          ),
          publicShopsProvider.overrideWith(
            (ref) => Stream.value(const <Shop>[]),
          ),
          publicSettingsProvider.overrideWith(
            (ref) => Stream.value(const AppSettings()),
          ),
          uiControlsProvider.overrideWith((ref) async => const UiControlsConfig()),
          shoppingListProvider.overrideWith(() {
            final n = ShoppingListNotifier();
            Future<void>.microtask(() => n.addProduct(sampleProduct, null));
            return n;
          }),
        ],
        child: const MaterialApp(
          home: ShoppingCheckoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Pichli baar ka pata aur payment details auto-fill ho gayi hain (tap karke badal sakte hain)'),
      findsOneWidget,
    );
    expect(find.text('Station Road, Ward 7'), findsOneWidget);
    expect(find.text('9628447343'), findsOneWidget);

    final eveningChip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Evening 4 PM–6 PM'),
    );
    expect(eveningChip.selected, isTrue);
  });

  testWidgets('AdminUpiDeliverySettingsTab saves to both public settings & ui_controls and surfaces mirror errors', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const admin = AppUser(
      uid: 'admin-1',
      email: 'viveksingh02026@gmail.com',
      displayName: 'Super Admin',
      phone: '9628447343',
      role: UserRole.superAdmin,
      shopId: null,
      isActive: true,
    );
    final fakeSettings = FakeSettingsRepository();
    final uiRepo = _MemoryUiControlsRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appVariantProvider.overrideWithValue(AppVariant.admin),
          useCdnCatalogProvider.overrideWithValue(true),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(admin)),
          settingsRepositoryProvider.overrideWithValue(fakeSettings),
          uiControlsRepositoryProvider.overrideWithValue(uiRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AdminUpiDeliverySettingsTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Admin UPI ID'),
      '9628447343-1@mbkns',
    );
    final saveBtn = find.text('Save UPI & Delivery Settings');
    await Scrollable.ensureVisible(tester.element(saveBtn), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(
      find.text('UPI & Delivery Settings saved and synced live.'),
      findsOneWidget,
    );
    expect(uiRepo.latest.global.adminUpiId, '9628447343-1@mbkns');
    final savedSettings = await fakeSettings.watchPublicSettings().first;
    expect(savedSettings.adminUpiId, '9628447343-1@mbkns');

    // Verify ui_controls failure is NOT silently swallowed.
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          appVariantProvider.overrideWithValue(AppVariant.admin),
          useCdnCatalogProvider.overrideWithValue(true),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(admin)),
          settingsRepositoryProvider.overrideWithValue(fakeSettings),
          uiControlsRepositoryProvider.overrideWithValue(_FailingUiControlsRepo()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AdminUpiDeliverySettingsTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final saveBtn2 = find.text('Save UPI & Delivery Settings');
    await Scrollable.ensureVisible(tester.element(saveBtn2), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn2);
    await tester.pumpAndSettle();

    expect(find.textContaining('Save failed:'), findsOneWidget);
  });
}
