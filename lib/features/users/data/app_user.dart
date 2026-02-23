import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.username,
    required this.usernameLower,
    required this.bio,
    required this.lastSeenVisibility,
    required this.isOnline,
    required this.fcmTokens,
    required this.createdAt,
    required this.updatedAt,
    required this.lastSeenAt,
    required this.displayNameLower,
  });

  final String uid;
  final String email;
  final String displayName;
  final String username;
  final String usernameLower;
  final String bio;
  final String lastSeenVisibility;
  final bool isOnline;
  final List<String> fcmTokens;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastSeenAt;
  final String displayNameLower;

  factory AppUser.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(Object? value) {
      if (value is Timestamp) {
        return value.toDate();
      }
      return null;
    }

    return AppUser(
      uid: map['uid'] as String? ?? '',
      email: map['email'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Unknown',
      username: map['username'] as String? ?? '',
      usernameLower: map['usernameLower'] as String? ?? '',
      bio: map['bio'] as String? ?? '',
      lastSeenVisibility: map['lastSeenVisibility'] as String? ?? 'everyone',
      isOnline: map['isOnline'] as bool? ?? false,
      fcmTokens: (map['fcmTokens'] as List<dynamic>? ?? <dynamic>[])
          .map((token) => token.toString())
          .toList(),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
      lastSeenAt: parseDate(map['lastSeenAt']),
      displayNameLower:
          map['displayNameLower'] as String? ??
          ((map['displayName'] as String?)?.toLowerCase() ?? ''),
    );
  }

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final withFallbackUid = <String, dynamic>{...data};
    if ((withFallbackUid['uid'] as String?)?.isEmpty ?? true) {
      withFallbackUid['uid'] = doc.id;
    }
    return AppUser.fromMap(withFallbackUid);
  }
}
