import 'package:chat/features/users/data/users_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

class PresenceService with WidgetsBindingObserver {
  PresenceService({
    required FirebaseAuth auth,
    required UsersRepository usersRepository,
  })  : _auth = auth,
        _usersRepository = usersRepository;

  final FirebaseAuth _auth;
  final UsersRepository _usersRepository;

  bool _isStarted = false;

  void start() {
    if (_isStarted) {
      return;
    }
    _isStarted = true;
    WidgetsBinding.instance.addObserver(this);
    _setOnline();
  }

  Future<void> stop() async {
    if (!_isStarted) {
      return;
    }
    _isStarted = false;
    WidgetsBinding.instance.removeObserver(this);
    await _setOffline();
  }

  Future<void> _setOnline() async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }
    await _usersRepository.updatePresence(uid: user.uid, isOnline: true);
  }

  Future<void> _setOffline() async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }
    await _usersRepository.updatePresence(uid: user.uid, isOnline: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _setOnline();
      return;
    }
    _setOffline();
  }
}
