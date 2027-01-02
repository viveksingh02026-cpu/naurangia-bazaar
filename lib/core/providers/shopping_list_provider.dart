import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Identifies products belonging to the Home Delivery catalog.
bool isHomeDeliveryShop(Shop? shop) {
  if (shop == null) return false;
  if (shop.shopId == AppDeliveryConfig.homeDeliveryShopId) return true;
  return shop.name.trim().toLowerCase().contains('home delivery');
}

/// Resolves `minOrderAmount`, `deliveryFee`, `deliverySlots`, and dynamic
/// `announcementText` from Firestore (`settings/public`) or CDN (`ui_controls`)
/// with safe defaults when documents or fields do not exist yet.
final appDeliveryConfigProvider = Provider<AppDeliveryConfig>((ref) {
  final settings = ref.watch(publicSettingsProvider).value;
  final controls = ref.watch(uiControlsProvider).value;

  final minOrder = (settings?.minOrderAmount != null &&
          settings!.minOrderAmount > 0 &&
          settings.minOrderAmount != AppDeliveryConfig.defaultMinOrderAmount)
      ? settings.minOrderAmount
      : (controls?.global.minOrderAmount ??
          settings?.minOrderAmount ??
          AppDeliveryConfig.defaultMinOrderAmount);

  final deliveryFee = (settings?.deliveryFee != null &&
          settings!.deliveryFee >= 0 &&
          settings.deliveryFee != AppDeliveryConfig.defaultDeliveryFee)
      ? settings.deliveryFee
      : (controls?.global.deliveryFee ??
          settings?.deliveryFee ??
          AppDeliveryConfig.defaultDeliveryFee);

  final rawAnnouncement =
      (settings?.announcementText.trim().isNotEmpty ?? false)
          ? settings!.announcementText.trim()
          : (controls?.global.announcementText.trim() ?? '');

  final slots = (settings?.deliverySlots.isNotEmpty ?? false)
      ? settings!.deliverySlots
      : AppDeliveryConfig.defaultDeliverySlots;

  return AppDeliveryConfig(
    minOrderAmount: minOrder > 0 ? minOrder : AppDeliveryConfig.defaultMinOrderAmount,
    deliveryFee: deliveryFee >= 0 ? deliveryFee : AppDeliveryConfig.defaultDeliveryFee,
    announcementText: rawAnnouncement,
    deliverySlots: slots,
  );
});

/// Riverpod Notifier managing the customer's persistent Shopping List.
/// Persists to `SharedPreferences` so items survive app restarts without login.
class ShoppingListNotifier extends Notifier<List<ShoppingListItem>> {
  static const String prefsKey = 'nb_shopping_list_v1';
  bool _restoreStarted = false;
  bool _mutatedBeforeRestore = false;

  @override
  List<ShoppingListItem> build() {
    if (!_restoreStarted) {
      _restoreStarted = true;
      Future<void>.microtask(_restore);
    }
    return const <ShoppingListItem>[];
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.trim().isEmpty || _mutatedBeforeRestore) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return;
      final restored = <ShoppingListItem>[];
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          final item = ShoppingListItem.fromJson(entry);
          if (item.productId.isNotEmpty && item.quantity > 0) {
            restored.add(item);
          }
        }
      }
      if (!_mutatedBeforeRestore && restored.isNotEmpty) {
        state = List<ShoppingListItem>.unmodifiable(restored);
      }
    } catch (_) {
      // Safe fallback: start with empty list if stored JSON is unreadable.
    }
  }

  Future<void> _persist(List<ShoppingListItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
      await prefs.setString(prefsKey, encoded);
    } catch (_) {
      // Ignore persistence write errors so UI stays responsive.
    }
  }

  void _updateState(List<ShoppingListItem> next) {
    _mutatedBeforeRestore = true;
    state = List<ShoppingListItem>.unmodifiable(next);
    unawaited(_persist(next));
  }

  void addProduct(Product product, Shop? shop, {int quantityDelta = 1}) {
    final idx = state.indexWhere((i) => i.productId == product.productId);
    if (idx == -1) {
      final next = <ShoppingListItem>[
        ...state,
        ShoppingListItem.fromProduct(product, shop, quantity: quantityDelta),
      ];
      _updateState(next);
      return;
    }
    final existing = state[idx];
    final nextQty = (existing.quantity + quantityDelta).clamp(1, 999);
    final next = List<ShoppingListItem>.from(state);
    next[idx] = existing.copyWith(
      quantity: nextQty,
      unitPrice: product.price,
      mrp: product.effectiveMrp,
      imageUrl: product.imageUrl.isNotEmpty ? product.imageUrl : existing.imageUrl,
      shopName: (shop?.name.isNotEmpty ?? false) ? shop!.name : existing.shopName,
    );
    _updateState(next);
  }

  void increment(String productId) {
    final idx = state.indexWhere((i) => i.productId == productId);
    if (idx == -1) return;
    final next = List<ShoppingListItem>.from(state);
    next[idx] = next[idx].copyWith(quantity: next[idx].quantity + 1);
    _updateState(next);
  }

  /// Decrements item quantity; removes the item completely when qty is 1.
  void decrement(String productId) {
    final idx = state.indexWhere((i) => i.productId == productId);
    if (idx == -1) return;
    final current = state[idx];
    if (current.quantity <= 1) {
      remove(productId);
      return;
    }
    final next = List<ShoppingListItem>.from(state);
    next[idx] = current.copyWith(quantity: current.quantity - 1);
    _updateState(next);
  }

  void remove(String productId) {
    final next = state.where((i) => i.productId != productId).toList();
    _updateState(next);
  }

  void clear() {
    _updateState(const <ShoppingListItem>[]);
  }
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, List<ShoppingListItem>>(
  ShoppingListNotifier.new,
);

final shoppingListByProductIdProvider =
    Provider<Map<String, ShoppingListItem>>((ref) {
  final items = ref.watch(shoppingListProvider);
  return <String, ShoppingListItem>{
    for (final item in items) item.productId: item,
  };
});

/// Total units count (sum of quantities) shown in badges and mini-bar.
final shoppingListTotalUnitsProvider = Provider<int>((ref) {
  final items = ref.watch(shoppingListProvider);
  return items.fold<int>(0, (sum, item) => sum + item.quantity);
});

/// Number of distinct line items.
final shoppingListLineCountProvider = Provider<int>((ref) {
  return ref.watch(shoppingListProvider).length;
});

final shoppingListSubtotalProvider = Provider<double>((ref) {
  final items = ref.watch(shoppingListProvider);
  final liveProducts =
      ref.watch(publicProductsProvider).value ?? const <Product>[];
  final byId = {for (final p in liveProducts) p.productId: p};
  return items.fold<double>(0.0, (sum, item) {
    final price = byId[item.productId]?.price ?? item.unitPrice;
    return sum + (price * item.quantity);
  });
});

final shoppingListRemainingProvider = Provider<double>((ref) {
  final subtotal = ref.watch(shoppingListSubtotalProvider);
  final config = ref.watch(appDeliveryConfigProvider);
  final diff = config.minOrderAmount - subtotal;
  return diff > 0 ? diff : 0.0;
});

final isMinOrderMetProvider = Provider<bool>((ref) {
  final subtotal = ref.watch(shoppingListSubtotalProvider);
  final config = ref.watch(appDeliveryConfigProvider);
  return subtotal > 0 && subtotal >= config.minOrderAmount;
});

final shoppingListGrandTotalProvider = Provider<double>((ref) {
  final subtotal = ref.watch(shoppingListSubtotalProvider);
  if (subtotal <= 0) return 0.0;
  final config = ref.watch(appDeliveryConfigProvider);
  return subtotal + config.deliveryFee;
});

class AppUpiConfig {
  const AppUpiConfig({
    this.upiId = '',
    this.upiName = 'Naurangia Bazaar',
    this.upiQrUrl = '',
  });

  final String upiId;
  final String upiName;
  final String upiQrUrl;

  bool get isConfigured =>
      upiId.trim().isNotEmpty && upiId.trim().contains('@');
}

/// Resolves Super Admin UPI settings from `settings/public`, falling back
/// to `settings/ui_controls.global` (CDN-cached in customer mode).
final appUpiConfigProvider = Provider<AppUpiConfig>((ref) {
  final settings = ref.watch(publicSettingsProvider).value;
  final controls = ref.watch(uiControlsProvider).value;

  final upiId = (settings?.adminUpiId.trim().isNotEmpty ?? false)
      ? settings!.adminUpiId.trim()
      : (controls?.global.adminUpiId.trim() ?? '');
  final upiName = (settings?.adminUpiName.trim().isNotEmpty ?? false)
      ? settings!.adminUpiName.trim()
      : ((controls?.global.adminUpiName.trim().isNotEmpty ?? false)
          ? controls!.global.adminUpiName.trim()
          : 'Naurangia Bazaar');
  final upiQrUrl = (settings?.adminUpiQrUrl.trim().isNotEmpty ?? false)
      ? settings!.adminUpiQrUrl.trim()
      : (controls?.global.adminUpiQrUrl.trim() ?? '');

  return AppUpiConfig(
    upiId: upiId,
    upiName: upiName,
    upiQrUrl: upiQrUrl,
  );
});

/// Fetches live Admin UPI config directly from Firestore (`settings/public` with
/// `settings/ui_controls` fallback) ONLY when the customer opens the UPI payment
/// screen or taps Refresh UPI. Falls back cleanly to `appUpiConfigProvider` so
/// offline/test environments never break.
final liveUpiConfigProvider = FutureProvider.autoDispose<AppUpiConfig>((ref) async {
  final cached = ref.watch(appUpiConfigProvider);
  if (Firebase.apps.isEmpty) {
    return cached;
  }
  try {
    final snap =
        await AppConfig.getFirestore().collection('settings').doc('public').get();
    if (snap.exists) {
      final s = AppSettings.fromDocument(snap);
      if (s.adminUpiId.trim().isNotEmpty || s.adminUpiQrUrl.trim().isNotEmpty) {
        return AppUpiConfig(
          upiId: s.adminUpiId.trim(),
          upiName: s.adminUpiName.trim().isNotEmpty
              ? s.adminUpiName.trim()
              : 'Naurangia Bazaar',
          upiQrUrl: s.adminUpiQrUrl.trim(),
        );
      }
    }
  } catch (_) {
    // Fall back to ui_controls below.
  }
  try {
    final controls = await ref.read(uiControlsRepositoryProvider).fetchUiControls(
          forceRefresh: true,
          preferLiveFirestore: true,
        );
    final g = controls.global;
    if (g.adminUpiId.trim().isNotEmpty || g.adminUpiQrUrl.trim().isNotEmpty) {
      return AppUpiConfig(
        upiId: g.adminUpiId.trim(),
        upiName: g.adminUpiName.trim().isNotEmpty
            ? g.adminUpiName.trim()
            : 'Naurangia Bazaar',
        upiQrUrl: g.adminUpiQrUrl.trim(),
      );
    }
  } catch (_) {
    // Return cached fallback below.
  }
  return cached;
});
