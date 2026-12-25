import 'package:url_launcher/url_launcher.dart';

/// Utilities for parsing YouTube links, resolving lightweight thumbnails,
/// and launching tutorial videos safely on low-end Android & Web devices.
class YoutubeUtils {
  const YoutubeUtils._();

  static final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static const Set<String> _youtubeHosts = <String>{
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtu.be',
    'www.youtu.be',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  };

  /// Extracts the 11-character YouTube Video ID from standard YouTube URLs
  /// (`youtube.com/watch?v=...`, `youtu.be/...`, `youtube.com/shorts/...`,
  /// `youtube.com/embed/...`, `youtube.com/live/...`). Returns `null` if invalid.
  static String? extractVideoId(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final candidateText =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : (trimmed.contains('youtube.com') || trimmed.contains('youtu.be')
                ? 'https://$trimmed'
                : '');
    if (candidateText.isEmpty) return null;

    final uri = Uri.tryParse(candidateText);
    if (uri == null || !uri.hasAuthority) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;

    final host = uri.host.toLowerCase();
    if (!_youtubeHosts.contains(host)) return null;

    String? candidateId;
    if (host == 'youtu.be' || host == 'www.youtu.be') {
      if (uri.pathSegments.isNotEmpty) {
        candidateId = uri.pathSegments.first.trim();
      }
    } else {
      final vParam = uri.queryParameters['v']?.trim();
      if (vParam != null && vParam.isNotEmpty) {
        candidateId = vParam;
      } else if (uri.pathSegments.length >= 2) {
        final first = uri.pathSegments[0].toLowerCase();
        if (first == 'shorts' ||
            first == 'embed' ||
            first == 'live' ||
            first == 'v') {
          candidateId = uri.pathSegments[1].trim();
        }
      }
    }

    if (candidateId == null) return null;
    return _videoIdPattern.hasMatch(candidateId) ? candidateId : null;
  }

  /// Returns `https://img.youtube.com/vi/<videoId>/hqdefault.jpg` (or custom quality)
  /// when [rawUrl] resolves to a valid YouTube Video ID.
  static String? thumbnailUrl(
    String rawUrl, {
    String quality = 'hqdefault',
  }) {
    final id = extractVideoId(rawUrl);
    if (id == null) return null;
    return 'https://img.youtube.com/vi/$id/$quality.jpg';
  }

  static Uri? normalizeWatchUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    final withScheme =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : 'https://$trimmed';
    final uri = Uri.tryParse(withScheme);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  /// Launches a YouTube video externally (YouTube app / browser) cleanly with
  /// an in-app browser fallback for lightweight APK compatibility.
  static Future<bool> launchYoutubeUrl(String rawUrl) async {
    final uri = normalizeWatchUri(rawUrl);
    if (uri == null) return false;
    try {
      final openedExternal = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (openedExternal) return true;
    } catch (_) {
      // Fallback below
    }
    try {
      final openedInApp = await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
      );
      if (openedInApp) return true;
    } catch (_) {
      // Fallback below
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}
