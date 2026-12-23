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

  static bool isValidImageUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return true;
    final parsed = Uri.tryParse(trimmed);
    return parsed != null &&
        parsed.hasScheme &&
        (parsed.scheme == 'https' || parsed.scheme == 'http') &&
        parsed.host.isNotEmpty;
  }
}
