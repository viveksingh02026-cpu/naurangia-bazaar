import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UiControlsPublishResult {
  const UiControlsPublishResult({
    required this.config,
    required this.cdnModeEnabled,
    required this.publishedAt,
  });

  final UiControlsConfig config;
  final bool cdnModeEnabled;
  final DateTime publishedAt;
}

abstract class UiControlsRepository {
  /// Quota-safe cached one-time read (`get()` in Firestore mode, CDN `/data/ui_controls.json` in Customer CDN mode).
  /// Never attaches a continuous `snapshots()` listener.
  Future<UiControlsConfig> fetchUiControls({
    bool forceRefresh = false,
    bool preferLiveFirestore = false,
  });

  /// Atomic publish of `settings/ui_controls` + immutable audit log (Super Admin only).
  Future<UiControlsPublishResult> saveUiControls({
    required AppUser actor,
    required UiControlsConfig nextConfig,
    required UiControlsConfig previousConfig,
    List<String> changedKeys = const <String>[],
  });

  /// Atomic reset of `settings/ui_controls` to safe defaults (Super Admin only).
  Future<UiControlsPublishResult> resetToDefaults({
    required AppUser actor,
    required UiControlsConfig previousConfig,
  });
}

class FirestoreUiControlsRepository implements UiControlsRepository {
  FirestoreUiControlsRepository({
    FirebaseFirestore? firestore,
    http.Client? httpClient,
    this.cacheTtl = const Duration(minutes: 15),
    DateTime Function()? now,
    bool? useCdnCatalog,
    String? cdnBaseUrl,
  })  : _explicitFirestore = firestore,
        _http = httpClient ?? http.Client(),
        _now = now ?? DateTime.now,
        _useCdnCatalog = useCdnCatalog ?? AppConfig.useCdnCatalog,
        _cdnBaseUrl = cdnBaseUrl ?? AppConfig.cdnBaseUrl;

  final FirebaseFirestore? _explicitFirestore;
  final http.Client _http;
  final Duration cacheTtl;
  final DateTime Function() _now;
  final bool _useCdnCatalog;
  final String _cdnBaseUrl;

  static const String _cachePayloadKey = 'nb_ui_controls_payload_v1';
  static const String _cacheTsKey = 'nb_ui_controls_ts_v1';

  FirebaseFirestore? get _firestoreOrNull {
    if (_explicitFirestore != null) return _explicitFirestore;
    if (Firebase.apps.isEmpty) return null;
    return AppConfig.getFirestore();
  }

  FirebaseFirestore get _firestore =>
      _explicitFirestore ?? AppConfig.getFirestore();

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection('settings').doc('ui_controls');

  CollectionReference<Map<String, dynamic>> get _auditLogs =>
      _firestore.collection('auditLogs');

  @override
  Future<UiControlsConfig> fetchUiControls({
    bool forceRefresh = false,
    bool preferLiveFirestore = false,
  }) async {
    SharedPreferences? prefs;
    String? cachedPayload;
    var cachedTsMs = 0;
    try {
      prefs = await SharedPreferences.getInstance();
      cachedPayload = prefs.getString(_cachePayloadKey);
      cachedTsMs = prefs.getInt(_cacheTsKey) ?? 0;
    } catch (_) {}

    final ageMs = _now().millisecondsSinceEpoch - cachedTsMs;
    final isFresh = !forceRefresh &&
        cachedPayload != null &&
        cachedTsMs > 0 &&
        ageMs >= 0 &&
        ageMs < cacheTtl.inMilliseconds;

    if (isFresh) {
      final decoded = _tryDecode(cachedPayload);
      if (decoded != null) return decoded;
    }

    // Customer CDN mode: read /data/ui_controls.json so Customer sessions incur 0 Firestore reads.
    if (_useCdnCatalog && !preferLiveFirestore) {
      final cdnConfig = await _fetchFromCdn();
      if (cdnConfig != null) {
        if (prefs != null) await _writeCache(prefs, cdnConfig);
        return cdnConfig;
      }
      final stale = cachedPayload != null ? _tryDecode(cachedPayload) : null;
      return stale ?? UiControlsConfig.defaults();
    }

    // Live Firestore one-time get() (no onSnapshot listener).
    try {
      final db = _firestoreOrNull;
      if (db == null) {
        final stale = cachedPayload != null ? _tryDecode(cachedPayload) : null;
        return stale ?? UiControlsConfig.defaults();
      }
      final snap = await db.collection('settings').doc('ui_controls').get();
      final config = UiControlsConfig.fromDocument(snap);
      if (prefs != null) await _writeCache(prefs, config);
      return config;
    } catch (_) {
      final stale = cachedPayload != null ? _tryDecode(cachedPayload) : null;
      return stale ?? UiControlsConfig.defaults();
    }
  }

  @override
  Future<UiControlsPublishResult> saveUiControls({
    required AppUser actor,
    required UiControlsConfig nextConfig,
    required UiControlsConfig previousConfig,
    List<String> changedKeys = const <String>[],
  }) async {
    if (!actor.isSuperAdmin) {
      throw const AuthActionException(
        'permission-denied',
        'Only Super Admin can publish UI & System Controls.',
      );
    }

    final bumped = nextConfig.copyWith(
      configVersion: previousConfig.configVersion + 1,
      updatedByUid: actor.uid,
    );

    final batch = _firestore.batch();
    batch.set(
      _doc,
      bumped.toFirestoreMap(actorUid: actor.uid),
    );

    final logRef = _auditLogs.doc();
    batch.set(
      logRef,
      AuditLog(
        logId: logRef.id,
        actorUid: actor.uid,
        actorRole: actor.role,
        action: 'ui_controls_publish',
        entityType: 'settings',
        entityId: 'ui_controls',
        summary:
            'Published UI controls v${bumped.configVersion} (${changedKeys.isEmpty ? 'bulk update' : changedKeys.join(', ')})',
        previousValue: 'v${previousConfig.configVersion}',
        newValue: 'v${bumped.configVersion}',
        assignedAreas: actor.assignedAreas,
        changedKeys: changedKeys,
      ).toCreateFirestoreMap(),
    );

    await batch.commit();

    final now = _now();
    final saved = bumped.copyWith(updatedAt: now);
    final prefs = await SharedPreferences.getInstance();
    await _writeCache(prefs, saved);

    return UiControlsPublishResult(
      config: saved,
      cdnModeEnabled: _useCdnCatalog,
      publishedAt: now,
    );
  }

  @override
  Future<UiControlsPublishResult> resetToDefaults({
    required AppUser actor,
    required UiControlsConfig previousConfig,
  }) async {
    if (!actor.isSuperAdmin) {
      throw const AuthActionException(
        'permission-denied',
        'Only Super Admin can reset UI & System Controls.',
      );
    }

    final resetConfig = UiControlsConfig.defaults().copyWith(
      configVersion: previousConfig.configVersion + 1,
      updatedByUid: actor.uid,
    );

    final batch = _firestore.batch();
    batch.set(
      _doc,
      resetConfig.toFirestoreMap(actorUid: actor.uid),
    );

    final logRef = _auditLogs.doc();
    batch.set(
      logRef,
      AuditLog(
        logId: logRef.id,
        actorUid: actor.uid,
        actorRole: actor.role,
        action: 'ui_controls_reset',
        entityType: 'settings',
        entityId: 'ui_controls',
        summary: 'Reset UI & System Controls to defaults (v${resetConfig.configVersion})',
        previousValue: 'v${previousConfig.configVersion}',
        newValue: 'v${resetConfig.configVersion}',
        changedKeys: const <String>['reset_all'],
      ).toCreateFirestoreMap(),
    );

    await batch.commit();

    final now = _now();
    final saved = resetConfig.copyWith(updatedAt: now);
    final prefs = await SharedPreferences.getInstance();
    await _writeCache(prefs, saved);

    return UiControlsPublishResult(
      config: saved,
      cdnModeEnabled: _useCdnCatalog,
      publishedAt: now,
    );
  }

  Future<UiControlsConfig?> _fetchFromCdn() async {
    final base = _cdnBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) return null;
    try {
      final uri = Uri.parse('$base/data/ui_controls.json');
      final res = await _http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return null;
      }
      final raw = jsonDecode(res.body);
      if (raw is! Map) return null;
      return UiControlsConfig.fromMap(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  UiControlsConfig? _tryDecode(String payload) {
    try {
      final raw = jsonDecode(payload);
      if (raw is Map) {
        return UiControlsConfig.fromMap(Map<String, dynamic>.from(raw));
      }
    } catch (_) {}
    return null;
  }

  Future<void> _writeCache(
    SharedPreferences prefs,
    UiControlsConfig config,
  ) async {
    try {
      await prefs.setString(_cachePayloadKey, jsonEncode(config.toJsonMap()));
      await prefs.setInt(_cacheTsKey, _now().millisecondsSinceEpoch);
    } catch (_) {}
  }
}
