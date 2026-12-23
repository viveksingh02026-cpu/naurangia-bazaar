import 'package:intl/intl.dart';

class AppFormatters {
  const AppFormatters._();

  static final NumberFormat _inrWhole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimal = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static String formatPrice(double price) {
    if (price == price.roundToDouble()) {
      return _inrWhole.format(price);
    }
    return _inrDecimal.format(price);
  }

  static String formatRelativeTime(
    DateTime? dateTime, {
    String languageCode = 'en',
    DateTime? now,
  }) {
    if (dateTime == null) {
      return languageCode == 'hi' ? 'हाल ही में' : 'Recently';
    }
    final reference = now ?? DateTime.now();
    final diff = reference.difference(dateTime);
    final isHi = languageCode == 'hi';

    if (diff.inSeconds < 60) {
      return isHi ? 'अभी-अभी' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return isHi ? '$m मिनट पहले' : '${m}m ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return isHi ? '$h घंटे पहले' : '${h}h ago';
    }
    if (diff.inDays < 7) {
      final d = diff.inDays;
      return isHi ? '$d दिन पहले' : '${d}d ago';
    }
    return DateFormat('dd MMM yyyy').format(dateTime);
  }
}
