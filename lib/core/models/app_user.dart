import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/admin_permissions.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/user_role.dart';
import 'package:naurangia_bazaar/core/models/verification_status.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.phone,
    required this.role,
    required this.shopId,
    required this.isActive,
    this.areaId = 'naurangia',
    this.areaName = 'Naurangia',
    this.verificationStatus = VerificationStatus.approved,
    this.requestedShopId,
    this.adminStatus = 'active',
    this.permissions = const <String, bool>{},
    this.assignedAreas = const <String>[],
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final String phone;
  final UserRole role;
  final String? shopId;
  final bool isActive;
  final String areaId;
  final String areaName;
  final VerificationStatus verificationStatus;
  final String? requestedShopId;
  final String adminStatus;
  final Map<String, bool> permissions;
  final List<String> assignedAreas;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isStaffSuspended =>
      role.isAdminLevel && (!isActive || adminStatus == 'suspended');

  bool get isSuperAdmin =>
      isActive &&
      adminStatus != 'suspended' &&
      (role == UserRole.superAdmin ||
          email.trim().toLowerCase() == AppConfig.superAdminEmail);

  bool get isSubAdmin =>
      isActive &&
      adminStatus != 'suspended' &&
      !isSuperAdmin &&
      (role == UserRole.subAdmin || role == UserRole.admin);

  bool get isAreaManager =>
      isActive &&
      adminStatus != 'suspended' &&
      !isSuperAdmin &&
      role == UserRole.areaManager;

  bool get isAdmin => isSuperAdmin || isSubAdmin || isAreaManager;

  bool hasPermission(String permissionKey) {
    if (!isActive || adminStatus == 'suspended') return false;
    if (isSuperAdmin) return true;
    if (role == UserRole.admin && permissions.isEmpty) {
      return AdminPermissionsCatalog.defaultsForLegacyAdmin()[permissionKey] ==
          true;
    }
    return permissions[permissionKey] == true;
  }

  bool canAccessArea(String targetAreaId) {
    if (!isActive || adminStatus == 'suspended') return false;
    if (isSuperAdmin || isSubAdmin) return true;
    if (!isAreaManager) return false;
    final cleanTarget = targetAreaId.trim().toLowerCase();
    if (cleanTarget.isEmpty) return false;
    return assignedAreas.any((a) => a.trim().toLowerCase() == cleanTarget);
  }

  bool get isCustomer => role == UserRole.customer && isActive;
  bool get isDeliveryBoy =>
      role == UserRole.deliveryBoy &&
      isActive &&
      adminStatus != 'suspended';

  bool canDeliverArea(String targetAreaId) {
    if (!isDeliveryBoy) return false;
    final cleanTarget = targetAreaId.trim().toLowerCase();
    if (cleanTarget.isEmpty) return false;
    return assignedAreas.any((a) => a.trim().toLowerCase() == cleanTarget);
  }

  bool get isPendingSeller =>
      role == UserRole.seller &&
      verificationStatus == VerificationStatus.pending;

  bool get isVerifiedSeller =>
      role == UserRole.seller &&
      isActive &&
      verificationStatus == VerificationStatus.approved &&
      shopId != null &&
      shopId!.trim().isNotEmpty;

  factory AppUser.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final parsedRole = UserRole.tryParse(map['role']) ?? UserRole.customer;
    final rawShopId = (map['shopId'] as String?)?.trim();
    final rawRequestedShopId = (map['requestedShopId'] as String?)?.trim();
    final rawStatus = VerificationStatus.tryParse(map['verificationStatus']);
    final isActive = parseBool(map['isActive'], fallback: false);

    // Fail-closed default: sellers missing verificationStatus are treated as pending.
    final resolvedStatus = rawStatus ??
        (isActive
            ? (parsedRole == UserRole.seller
                ? VerificationStatus.pending
                : VerificationStatus.approved)
            : VerificationStatus.suspended);

    final areaId = (map['areaId'] as String? ?? 'naurangia').trim();
    final areaName = (map['areaName'] as String? ?? 'Naurangia').trim();
    final rawAdminStatus =
        (map['adminStatus'] as String? ?? '').trim().toLowerCase();
    final resolvedAdminStatus = rawAdminStatus == 'suspended'
        ? 'suspended'
        : (isActive ? 'active' : 'suspended');
    final parsedPerms = <String, bool>{};
    final rawPerms = map['permissions'];
    if (rawPerms is Map) {
      rawPerms.forEach((key, value) {
        if (key is String && value is bool) {
          parsedPerms[key.trim()] = value;
        }
      });
    }
    final parsedAreas = (map['assignedAreas'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    return AppUser(
      uid: (map['uid'] as String?)?.trim().isNotEmpty == true
          ? (map['uid'] as String).trim()
          : (documentId ?? ''),
      email: (map['email'] as String? ?? '').trim(),
      displayName: (map['displayName'] as String? ?? '').trim(),
      phone: (map['phone'] as String? ?? '').trim(),
      role: parsedRole,
      shopId: (rawShopId == null || rawShopId.isEmpty) ? null : rawShopId,
      isActive: isActive,
      areaId: areaId.isEmpty ? 'naurangia' : areaId,
      areaName: areaName.isEmpty ? 'Naurangia' : areaName,
      verificationStatus: resolvedStatus,
      requestedShopId:
          (rawRequestedShopId == null || rawRequestedShopId.isEmpty)
              ? null
              : rawRequestedShopId,
      adminStatus: resolvedAdminStatus,
      permissions: parsedPerms,
      assignedAreas: parsedAreas,
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory AppUser.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AppUser.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'phone': phone,
      'role': role.value,
      'shopId': shopId,
      'isActive': isActive,
      'areaId': areaId,
      'areaName': areaName,
      'verificationStatus': verificationStatus.value,
      if (requestedShopId != null) 'requestedShopId': requestedShopId,
      if (role.isAdminLevel || role == UserRole.deliveryBoy)
        'adminStatus': adminStatus,
      if (permissions.isNotEmpty) 'permissions': permissions,
      if (assignedAreas.isNotEmpty) 'assignedAreas': assignedAreas,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'phone': phone,
      'role': role.value,
      'shopId': shopId,
      'isActive': isActive,
      'areaId': areaId,
      'areaName': areaName,
      'verificationStatus': verificationStatus.value,
      'requestedShopId': requestedShopId,
      'adminStatus': adminStatus,
      'permissions': permissions,
      'assignedAreas': assignedAreas,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  AppUser copyWith({
    String? email,
    String? displayName,
    String? phone,
    UserRole? role,
    String? shopId,
    bool clearShopId = false,
    bool? isActive,
    String? areaId,
    String? areaName,
    VerificationStatus? verificationStatus,
    String? requestedShopId,
    String? adminStatus,
    Map<String, bool>? permissions,
    List<String>? assignedAreas,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppUser(
      uid: uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      shopId: clearShopId ? null : (shopId ?? this.shopId),
      isActive: isActive ?? this.isActive,
      areaId: areaId ?? this.areaId,
      areaName: areaName ?? this.areaName,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      requestedShopId: requestedShopId ?? this.requestedShopId,
      adminStatus: adminStatus ?? this.adminStatus,
      permissions: permissions ?? this.permissions,
      assignedAreas: assignedAreas ?? this.assignedAreas,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
