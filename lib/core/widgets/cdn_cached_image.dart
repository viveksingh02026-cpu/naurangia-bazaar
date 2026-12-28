import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight in-memory + SharedPreferences image cache for Android & Web.
///
/// Images are fetched lazily ONLY when the widget mounts into the viewport
/// (inside `ListView.builder` / `GridView.builder`), cached locally on the
/// phone, and served offline after first load.
class CdnImageCache {
  CdnImageCache._();

  static final Map<String, Uint8List> _memCache = <String, Uint8List>{};
  static const int _maxMemEntries = 120;
  static const int _maxPersistBytes = 120 * 1024; // 120 KB per cached image
  static const String _prefix = 'nb_img_v1_';

  static String _cacheKey(String url) => '$_prefix${base64Url.encode(utf8.encode(url))}';

  static Uint8List? getFromMemory(String url) => _memCache[url];

  static Future<Uint8List?> load(
    String url, {
    http.Client? client,
  }) async {
    if (url.isEmpty) return null;

    // 1. In-memory cache hit.
    final mem = _memCache[url];
    if (mem != null) return mem;

    // 2. Inline data URI support (legacy photos).
    if (url.startsWith('data:image/')) {
      final commaIdx = url.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(url.substring(commaIdx + 1));
          _storeMem(url, bytes);
          return bytes;
        } catch (_) {
          return null;
        }
      }
      return null;
    }

    // 3. Persistent device cache hit (works offline after airplane mode!).
    final prefs = await SharedPreferences.getInstance();
    final key = _cacheKey(url);
    final stored = prefs.getString(key);
    if (stored != null && stored.isNotEmpty) {
      try {
        final bytes = base64Decode(stored);
        _storeMem(url, bytes);
        return bytes;
      } catch (_) {
        // Corrupted entry; fall through to network fetch.
      }
    }

    // 4. Fetch from Cloudflare Pages & persist locally.
    try {
      final httpClient = client ?? http.Client();
      final res = await httpClient.get(Uri.parse(url)).timeout(
            const Duration(seconds: 10),
          );
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final bytes = res.bodyBytes;
        _storeMem(url, bytes);
        if (bytes.length <= _maxPersistBytes) {
          await prefs.setString(key, base64Encode(bytes));
        }
        return bytes;
      }
    } catch (_) {
      // Offline or CDN unreachable; return null so placeholder renders cleanly.
    }
    return null;
  }

  static void _storeMem(String url, Uint8List bytes) {
    if (_memCache.length >= _maxMemEntries) {
      _memCache.remove(_memCache.keys.first);
    }
    _memCache[url] = bytes;
  }
}

/// Lazy-loading cached image widget for Cloudflare Pages static photos.
class CdnCachedImage extends StatefulWidget {
  const CdnCachedImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;

  @override
  State<CdnCachedImage> createState() => _CdnCachedImageState();
}

class _CdnCachedImageState extends State<CdnCachedImage> {
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant CdnCachedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    final mem = CdnImageCache.getFromMemory(widget.url);
    if (mem != null) {
      if (mounted) {
        setState(() {
          _bytes = mem;
          _loading = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _loading = true);
    final loaded = await CdnImageCache.load(widget.url);
    if (!mounted) return;
    setState(() {
      _bytes = loaded;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (_bytes != null) {
      child = Image.memory(
        _bytes!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
      );
    } else if (_loading) {
      child = widget.placeholder ??
          Container(
            width: widget.width,
            height: widget.height,
            color: const Color(0xFFEDE7F6),
          );
    } else {
      child = widget.placeholder ??
          Container(
            width: widget.width,
            height: widget.height,
            color: const Color(0xFFF3F0F7),
            alignment: Alignment.center,
            child: const Icon(
              Icons.storefront_rounded,
              color: Color(0xFF9E9E9E),
            ),
          );
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: child,
      );
    }
    return child;
  }
}
