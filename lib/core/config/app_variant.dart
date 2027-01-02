import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Identifies which app entry point is running (`lib/main.dart` vs `lib/main_admin.dart`).
enum AppVariant {
  customer,
  admin,
}

final appVariantProvider = Provider<AppVariant>((ref) => AppVariant.customer);
