import 'package:url_launcher/url_launcher.dart';

class ContactLauncher {
  const ContactLauncher._();

  /// Normalizes Indian phone/WhatsApp inputs (10-digit mobile or +91...).
  static String normalizeDigits(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) {
      return '91$digits';
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return '91${digits.substring(1)}';
    }
    return digits;
  }

  static Uri? buildPhoneUri(String rawPhone) {
    final trimmed = rawPhone.trim();
    if (trimmed.isEmpty) return null;
    final digits = normalizeDigits(trimmed);
    if (digits.length < 10) return null;
    return Uri(scheme: 'tel', path: '+$digits');
  }

  static Uri? buildWhatsAppUri(String rawWhatsapp, {String? message}) {
    final digits = normalizeDigits(rawWhatsapp);
    if (digits.length < 10) return null;
    return Uri.https(
      'wa.me',
      '/$digits',
      message != null && message.trim().isNotEmpty
          ? <String, String>{'text': message.trim()}
          : null,
    );
  }

  static Uri? buildUpiPaymentUri({
    required String upiId,
    required String payeeName,
    required double amount,
    required String orderId,
  }) {
    final pa = upiId.trim();
    if (pa.isEmpty || !pa.contains('@') || amount <= 0) return null;
    final pn = payeeName.trim().isNotEmpty ? payeeName.trim() : 'Naurangia Bazaar';
    final am = amount.toStringAsFixed(2);
    final tn = 'Order ${orderId.trim()}'.trim();
    return Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: <String, String>{
        'pa': pa,
        'pn': pn,
        'am': am,
        'cu': 'INR',
        'tn': tn,
      },
    );
  }

  static Future<bool> launchUpiPayment({
    required String upiId,
    required String payeeName,
    required double amount,
    required String orderId,
  }) async {
    final uri = buildUpiPaymentUri(
      upiId: upiId,
      payeeName: payeeName,
      amount: amount,
      orderId: orderId,
    );
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> callPhone(String rawPhone) async {
    final uri = buildPhoneUri(rawPhone);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openWhatsApp(
    String rawWhatsapp, {
    String? message,
  }) async {
    final uri = buildWhatsAppUri(rawWhatsapp, message: message);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static bool isValidImageUrl(
    String url, {
    int maxDataUriLength = 320000,
  }) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return true;
    if (trimmed.startsWith('data:image/')) {
      if (trimmed.length > maxDataUriLength) return false;
      final match = RegExp(
        r'^data:image/(jpeg|jpg|png|webp);base64,([A-Za-z0-9+/=]+)$',
      ).firstMatch(trimmed);
      if (match == null) return false;
      final payload = match.group(2) ?? '';
      return payload.length >= 4 && payload.length % 4 == 0;
    }
    if (trimmed.length > 500) return false;
    final parsed = Uri.tryParse(trimmed);
    return parsed != null &&
        parsed.hasScheme &&
        (parsed.scheme == 'https' || parsed.scheme == 'http') &&
        parsed.host.isNotEmpty;
  }
}
