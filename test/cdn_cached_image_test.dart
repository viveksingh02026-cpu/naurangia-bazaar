import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

// ignore: depend_on_referenced_packages
import 'package:file/file.dart' as f;
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/widgets/cdn_cached_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Minimal valid 1x1 transparent PNG.
final _onePxPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// Fake disk cache manager simulating an already-cached image when offline.
class _FakeOfflineCacheManager extends Fake implements BaseCacheManager {
  _FakeOfflineCacheManager(this._cachedFile);

  final f.File _cachedFile;
  int getFileStreamCalls = 0;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) async* {
    getFileStreamCalls += 1;
    yield FileInfo(
      _cachedFile,
      FileSource.Cache,
      DateTime.now().add(const Duration(days: 7)),
      url,
    );
  }
}

void main() {
  test('BazaarImageCacheManager enforces bounded disk cache limits', () {
    expect(BazaarImageCacheManager.maxCacheObjects, 300);
    expect(BazaarImageCacheManager.stalePeriod, const Duration(days: 7));
  });

  testWidgets('CdnCachedImage serves cached file offline WITHOUT touching SharedPreferences', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    late io.Directory tempDir;
    late f.File file;
    await tester.runAsync(() async {
      tempDir = await io.Directory.systemTemp.createTemp('nb_img_cache_test_');
      const localFs = LocalFileSystem();
      file = localFs.file('${tempDir.path}/sample.png');
      await file.writeAsBytes(_onePxPng);
    });

    final fakeCache = _FakeOfflineCacheManager(file);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CdnCachedImage(
            url: 'https://naurangia-bazaar.pages.dev/images/thumb/prod_1.jpg',
            width: 80,
            height: 80,
            cacheManager: fakeCache,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(fakeCache.getFileStreamCalls, 1);
    expect(find.byType(Image), findsOneWidget);

    // Ensure SharedPreferences was NEVER used for photo caching.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);

    await tester.runAsync(() async {
      await tempDir.delete(recursive: true);
    });
  });
}
