import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/user_role.dart';

class AuditLog {
  const AuditLog({
    required this.logId,
    required this.actorUid,
    required this.actorRole,
    required this.action,
    required this.entityType,
    required this.entityId,
    this.shopId,
    this.productId,
    required this.summary,
    this.previousValue,
    this.newValue,
    this.assignedAreas = const <String>[],
    this.changedKeys = const <String>[],
    this.timestamp,
  });

  final String logId;
  final String actorUid;
  final UserRole actorRole;
  final String action;
  final String entityType;
  final String entityId;
  final String? shopId;
  final String? productId;
  final String summary;
  final String? previousValue;
  final String? newValue;
  final List<String> assignedAreas;
  final List<String> changedKeys;
  final DateTime? timestamp;

  factory AuditLog.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final rawShopId = (map['shopId'] as String?)?.trim();
    final rawProductId = (map['productId'] as String?)?.trim();
    return AuditLog(
      logId: (map['logId'] as String?)?.trim().isNotEmpty == true
          ? (map['logId'] as String).trim()
          : (documentId ?? ''),
      actorUid: (map['actorUid'] as String? ?? '').trim(),
      actorRole: UserRole.tryParse(map['actorRole']) ?? UserRole.seller,
      action: (map['action'] as String? ?? '').trim(),
      entityType: (map['entityType'] as String? ?? '').trim(),
      entityId: (map['entityId'] as String? ?? '').trim(),
      shopId: (rawShopId == null || rawShopId.isEmpty) ? null : rawShopId,
      productId: (rawProductId == null || rawProductId.isEmpty)
          ? null
          : rawProductId,
      summary: (map['summary'] as String? ?? '').trim(),
      previousValue: (map['previousValue'] as String?)?.trim(),
      newValue: (map['newValue'] as String?)?.trim(),
      assignedAreas: (map['assignedAreas'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      changedKeys: (map['changedKeys'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      timestamp: parseFirestoreDate(map['timestamp']),
    );
  }

  factory AuditLog.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AuditLog.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'logId': logId,
      'actorUid': actorUid,
      'actorRole': actorRole.value,
      'action': action,
      'entityType': entityType,
      'entityId': entityId,
      'shopId': shopId,
      'productId': productId,
      'summary': summary,
      'previousValue': previousValue,
      'newValue': newValue,
      if (assignedAreas.isNotEmpty) 'assignedAreas': assignedAreas,
      if (changedKeys.isNotEmpty) 'changedKeys': changedKeys,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}
