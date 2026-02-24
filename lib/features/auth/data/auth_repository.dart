import 'package:chat/features/users/data/users_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository(this._auth, this._usersRepository);

  final FirebaseAuth _auth;
  final UsersRepository _usersRepository;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentAuthUser => _auth.currentUser;

  Future<UserCredential> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user != null) {
      await user.updateDisplayName(displayName.trim());
      await _usersRepository.upsertUser(
        uid: user.uid,
        email: user.email ?? email,
        displayName: displayName,
      );
    }

    return credential;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user != null) {
      final fallbackName = user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email ?? email).split('@').first;
      await _usersRepository.upsertUser(
        uid: user.uid,
        email: user.email ?? email,
        displayName: fallbackName,
      );
      await _usersRepository.updateLastSeen(user.uid);
    }

    return credential;
  }

  Future<void> signOut() {
    final user = _auth.currentUser;
    if (user != null) {
      _usersRepository.updatePresence(uid: user.uid, isOnline: false);
      _usersRepository.updateLastSeen(user.uid);
    }
    return _auth.signOut();
  }
}
