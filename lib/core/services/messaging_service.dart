import 'package:chat/features/users/data/users_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class MessagingService {
  MessagingService({
    required FirebaseAuth auth,
    required UsersRepository usersRepository,
    required FirebaseMessaging messaging,
  }) : _auth = auth,
       _usersRepository = usersRepository,
       _messaging = messaging;

  final FirebaseAuth _auth;
  final UsersRepository _usersRepository;
  final FirebaseMessaging _messaging;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) {
      return;
    }
    _isInitialized = true;

    await _requestPermission();
    if (!kIsWeb) {
      await _initLocalNotifications();
    }
    await _syncCurrentToken();

    _messaging.onTokenRefresh.listen((token) async {
      await _saveToken(token);
    });

    FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      if (notification == null) {
        return;
      }

      if (!kIsWeb) {
        await _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'chat_messages',
              'Chat Messages',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          payload: message.data['chatId'] as String?,
        );
      }
    });
  }

  Future<void> dispose() async {
    final user = _auth.currentUser;
    final token = await _messaging.getToken();
    if (user != null && token != null) {
      await _usersRepository.removeFcmToken(uid: user.uid, token: token);
    }
  }

  Future<void> _requestPermission() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
  }

  Future<void> _syncCurrentToken() async {
    final token = await _messaging.getToken(
      vapidKey: kIsWeb
          ? const String.fromEnvironment('FCM_WEB_VAPID_KEY')
          : null,
    );
    if (token == null) {
      return;
    }
    await _saveToken(token);
  }

  Future<void> _saveToken(String token) async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }
    await _usersRepository.saveFcmToken(uid: user.uid, token: token);
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const settings = InitializationSettings(android: androidSettings);
    await _localNotifications.initialize(settings);
  }
}
