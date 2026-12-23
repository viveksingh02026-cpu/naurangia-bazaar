import 'package:web/web.dart' as web;

/// Redirects 127.0.0.1 to localhost so Firebase Auth OAuth domain checks succeed.
bool redirectLoopbackIpToLocalhost() {
  try {
    final uri = Uri.parse(web.window.location.href);
    if (uri.host == '127.0.0.1') {
      final updated = uri.replace(host: 'localhost');
      web.window.location.replace(updated.toString());
      return true;
    }
  } catch (_) {}
  return false;
}

bool isEmbeddedIframe() {
  try {
    return web.window.self != web.window.top;
  } catch (_) {
    return true;
  }
}

String currentBrowserUrl() {
  try {
    return web.window.location.href;
  } catch (_) {
    return '';
  }
}
