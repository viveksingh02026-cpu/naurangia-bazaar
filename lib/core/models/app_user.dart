import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/user_role.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.phone,
    required this.role,
    required this.shopId,
    required this.isActive,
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
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isAdmin => role == UserRole.admin && isActive;
  bool get isCustomer => role == UserRole.customer && isActive;
  bool get isVerifiedSeller =>
      role == UserRole.seller &&
      isActive &&
      shopId != null &&
      shopId!.trim().isNotEmpty;

  factory AppUser.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final parsedRole = UserRole.tryParse(map['role']) ?? UserRole.customer;
    final rawShopId = (map['shopId'] as String?)?.trim();
    return AppUser(
      uid: (map['uid'] as String?)?.trim().isNotEmpty == true
          ? (map['uid'] as String).trim()
          : (documentId ?? ''),
      email: (map['email'] as String? ?? '').trim(),
      displayName: (map['displayName'] as String? ?? '').trim(),
      phone: (map['phone'] as String? ?? '').trim(),
      role: parsedRole,
      shopId: (rawShopId == null || rawShopId.isEmpty) ? null : rawShopId,
      isActive: parseBool(map['isActive'], fallback: false),
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory AppUser.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AppUser.fromMap(doc.data() ?? const <String, dynamic>{}, documentId: doc.id);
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
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
