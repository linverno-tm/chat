import 'package:chat/features/users/data/app_user.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class UsersRepository {
  UsersRepository(this._firestore, this._functions);

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _users {
    return _firestore.collection('users');
  }

  Future<void> upsertUser({
    required String uid,
    required String email,
    required String displayName,
  }) async {
    final trimmedName = displayName.trim();
    final lower = trimmedName.toLowerCase();
    final inferredUsername = _inferUsername(email, trimmedName);

    await _users.doc(uid).set({
      'uid': uid,
      'email': email,
      'displayName': trimmedName,
      'displayNameLower': lower,
      'username': inferredUsername,
      'usernameLower': inferredUsername.toLowerCase(),
      'bio': '',
      'lastSeenVisibility': 'everyone',
      'isOnline': true,
      'fcmTokens': FieldValue.arrayUnion(<String>[]),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastSeenAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateLastSeen(String uid) async {
    await _users.doc(uid).set({
      'lastSeenAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updatePresence({
    required String uid,
    required bool isOnline,
  }) async {
    await _users.doc(uid).set({
      'isOnline': isOnline,
      'lastSeenAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> saveFcmToken({
    required String uid,
    required String token,
  }) async {
    await _users.doc(uid).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> removeFcmToken({
    required String uid,
    required String token,
  }) async {
    await _users.doc(uid).set({
      'fcmTokens': FieldValue.arrayRemove([token]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<AppUser?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }
      return AppUser.fromDoc(doc);
    });
  }

  Future<AppUser?> getUser(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      return null;
    }
    return AppUser.fromDoc(doc);
  }

  Future<void> updateDisplayName({
    required String uid,
    required String displayName,
  }) async {
    final trimmedName = displayName.trim();
    await _users.doc(uid).update({
      'displayName': trimmedName,
      'displayNameLower': trimmedName.toLowerCase(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateProfile({
    required String uid,
    required String displayName,
    required String username,
    required String bio,
    required String lastSeenVisibility,
  }) async {
    final handle = username.replaceAll('@', '').trim().toLowerCase();
    final callable = _functions.httpsCallable('claimUsername');
    await callable.call({'uid': uid, 'username': handle});

    await _users.doc(uid).update({
      'displayName': displayName.trim(),
      'displayNameLower': displayName.trim().toLowerCase(),
      'username': handle,
      'usernameLower': handle,
      'bio': bio.trim(),
      'lastSeenVisibility': lastSeenVisibility,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<AppUser>> watchUsersForSearch({
    required String currentUid,
    required String query,
    int limit = 30,
  }) {
    final normalized = query.trim().toLowerCase();
    Query<Map<String, dynamic>> baseQuery = _users
        .orderBy('displayNameLower')
        .limit(limit);

    if (normalized.isNotEmpty) {
      final end = '$normalized\uf8ff';
      baseQuery = baseQuery.startAt([normalized]).endAt([end]);
    }

    return baseQuery.snapshots().map((snapshot) {
      return snapshot.docs
          .where((doc) => doc.id != currentUid)
          .map(AppUser.fromDoc)
          .toList();
    });
  }

  String _inferUsername(String email, String displayName) {
    final fromEmail = email.split('@').first.trim().toLowerCase();
    final sanitized = fromEmail.replaceAll(RegExp(r'[^a-z0-9_.]'), '');
    if (sanitized.isNotEmpty) {
      return sanitized;
    }

    final fromName = displayName.toLowerCase().replaceAll(' ', '_');
    final cleanName = fromName.replaceAll(RegExp(r'[^a-z0-9_.]'), '');
    return cleanName.isEmpty ? 'user' : cleanName;
  }
}
