import 'package:chat/core/services/connectivity_service.dart';
import 'package:chat/core/services/messaging_service.dart';
import 'package:chat/core/services/presence_service.dart';
import 'package:chat/features/auth/data/auth_repository.dart';
import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/data/chat_repository.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/features/users/data/users_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final cloudFunctionsProvider = Provider<FirebaseFunctions>((ref) {
  return FirebaseFunctions.instance;
});

final firebaseMessagingProvider = Provider<FirebaseMessaging>((ref) {
  return FirebaseMessaging.instance;
});

final usersRepositoryProvider = Provider<UsersRepository>((ref) {
  return UsersRepository(
    ref.watch(firestoreProvider),
    ref.watch(cloudFunctionsProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(usersRepositoryProvider),
  );
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(firestoreProvider));
});

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityService();
});

final messagingServiceProvider = Provider<MessagingService>((ref) {
  return MessagingService(
    auth: ref.watch(firebaseAuthProvider),
    usersRepository: ref.watch(usersRepositoryProvider),
    messaging: ref.watch(firebaseMessagingProvider),
  );
});

final presenceServiceProvider = Provider<PresenceService>((ref) {
  return PresenceService(
    auth: ref.watch(firebaseAuthProvider),
    usersRepository: ref.watch(usersRepositoryProvider),
  );
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

final currentUidProvider = Provider<String?>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  return user?.uid;
});

final currentAppUserProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) {
    return Stream.value(null);
  }
  return ref.watch(usersRepositoryProvider).watchUser(uid);
});

final chatsForCurrentUserProvider = StreamProvider<List<ChatThread>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) {
    return Stream.value(const <ChatThread>[]);
  }
  return ref.watch(chatRepositoryProvider).watchChatsForUser(uid);
});

final isOnlineProvider = StreamProvider<bool>((ref) {
  return ref.watch(connectivityServiceProvider).watchIsOnline();
});

class UserSearchParams {
  const UserSearchParams({
    required this.currentUid,
    required this.query,
    this.refreshKey = 0,
  });

  final String currentUid;
  final String query;
  final int refreshKey;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is UserSearchParams &&
        other.currentUid == currentUid &&
        other.query == query &&
        other.refreshKey == refreshKey;
  }

  @override
  int get hashCode => Object.hash(currentUid, query, refreshKey);
}

final usersSearchProvider =
    StreamProvider.family<List<AppUser>, UserSearchParams>((ref, params) {
      return ref
          .watch(usersRepositoryProvider)
          .watchUsersForSearch(
            currentUid: params.currentUid,
            query: params.query,
          );
    });

class PeerTypingParams {
  const PeerTypingParams({required this.chatId, required this.peerUid});

  final String chatId;
  final String peerUid;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PeerTypingParams &&
        other.chatId == chatId &&
        other.peerUid == peerUid;
  }

  @override
  int get hashCode => Object.hash(chatId, peerUid);
}

final peerTypingProvider = StreamProvider.family<bool, PeerTypingParams>((
  ref,
  params,
) {
  return ref
      .watch(chatRepositoryProvider)
      .watchPeerTyping(chatId: params.chatId, peerUid: params.peerUid);
});

final peerUserProvider = StreamProvider.family<AppUser?, String>((ref, uid) {
  return ref.watch(usersRepositoryProvider).watchUser(uid);
});

final chatDocumentProvider = StreamProvider.family<ChatThread?, String>((
  ref,
  chatId,
) {
  return ref.watch(chatRepositoryProvider).watchChat(chatId);
});
