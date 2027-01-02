import 'dart:convert';

import 'package:naurangia_bazaar/core/models/order.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted customer checkout & payment preferences for 1-tap repeat orders.
/// Stored locally in `SharedPreferences` keyed per Firebase user `uid` (with
/// a `'guest'` fallback before login).
class SavedCheckoutPreferences {
  const SavedCheckoutPreferences({
    this.areaId = '',
    this.areaName = '',
    this.landmark = '',
    this.mobileNumber = '',
    this.deliverySlot = '',
    this.paymentMethod = PaymentMethod.cod,
  });

  final String areaId;
  final String areaName;
  final String landmark;
  final String mobileNumber;
  final String deliverySlot;
  final PaymentMethod paymentMethod;

  bool get hasSavedDetails =>
      landmark.trim().isNotEmpty ||
      mobileNumber.trim().isNotEmpty ||
      deliverySlot.trim().isNotEmpty;

  factory SavedCheckoutPreferences.fromJson(Map<String, dynamic> json) {
    return SavedCheckoutPreferences(
      areaId: (json['areaId'] as String? ?? '').trim(),
      areaName: (json['areaName'] as String? ?? '').trim(),
      landmark: (json['landmark'] as String? ?? '').trim(),
      mobileNumber: (json['mobileNumber'] as String? ?? '').trim(),
      deliverySlot: (json['deliverySlot'] as String? ?? '').trim(),
      paymentMethod: PaymentMethod.fromString(json['paymentMethod']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'areaId': areaId.trim(),
        'areaName': areaName.trim(),
        'landmark': landmark.trim(),
        'mobileNumber': mobileNumber.trim(),
        'deliverySlot': deliverySlot.trim(),
        'paymentMethod': paymentMethod.value,
      };
}

class CheckoutPreferencesStorage {
  const CheckoutPreferencesStorage._();

  static const String _keyPrefix = 'nb_checkout_prefs_v1_';

  static String keyForUser(String? uid) {
    final clean = (uid ?? '').trim();
    return '$_keyPrefix${clean.isNotEmpty ? clean : 'guest'}';
  }

  static Future<SavedCheckoutPreferences?> load(String? uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(keyForUser(uid)) ??
          ((uid ?? '').trim().isNotEmpty
              ? prefs.getString(keyForUser(null))
              : null);
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final parsed = SavedCheckoutPreferences.fromJson(decoded);
      return parsed.hasSavedDetails || parsed.areaId.isNotEmpty ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(
    String? uid,
    SavedCheckoutPreferences value,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(keyForUser(uid), jsonEncode(value.toJson()));
    } catch (_) {
      // Non-fatal: checkout still works if local storage is unavailable.
    }
  }
}
