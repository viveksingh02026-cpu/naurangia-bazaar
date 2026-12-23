import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

enum FirestoreOperationType {
  create('create'),
  update('update'),
  delete('delete'),
  list('list'),
  get('get'),
  write('write');

  const FirestoreOperationType(this.value);
  final String value;
}

class FirestoreErrorLogger {
  const FirestoreErrorLogger._();

  static Never logAndRethrow(
    Object error,
    FirestoreOperationType operationType,
    String path, {
    FirebaseAuth? auth,
  }) {
    final user = auth?.currentUser;
    final info = <String, Object?>{
      'error': error.toString(),
      'operationType': operationType.value,
      'path': path,
      'authInfo': <String, Object?>{
        'userId': user?.uid,
        'email': user?.email,
        'emailVerified': user?.emailVerified,
        'isAnonymous': user?.isAnonymous,
        'tenantId': user?.tenantId,
      },
    };
    debugPrint('Firestore Error: ${jsonEncode(info)}');
    if (error is Exception) {
      throw error;
    }
    throw Exception(jsonEncode(info));
  }
}
