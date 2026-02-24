import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/auth/presentation/auth_screen.dart';
import 'package:chat/features/chats/presentation/chats_home_screen.dart';
import 'package:chat/shared/settings/app_preferences_controller.dart';
import 'package:chat/shared/theme/app_theme.dart';
import 'package:chat/shared/widgets/connection_banner.dart';
import 'package:chat/shared/widgets/loading_indicator.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatApp extends ConsumerStatefulWidget {
  const ChatApp({super.key});

  @override
  ConsumerState<ChatApp> createState() => _ChatAppState();
}

class _ChatAppState extends ConsumerState<ChatApp> {
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  ProviderSubscription<AsyncValue<User?>>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _authSubscription = ref.listenManual(authStateChangesProvider, (
      previous,
      next,
    ) async {
      final user = next.value;
      if (user == null) {
        await ref.read(presenceServiceProvider).stop();
        await ref.read(messagingServiceProvider).dispose();
        return;
      }
      ref.read(presenceServiceProvider).start();
      await ref.read(messagingServiceProvider).init();
    });
  }

  @override
  void dispose() {
    _authSubscription?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateChangesProvider);
    final onlineAsync = ref.watch(isOnlineProvider);
    final isOnline = onlineAsync.value ?? true;
    final preferences = ref.watch(appPreferencesProvider);

    return MaterialApp(
      title: 'Chat Messenger',
      debugShowCheckedModeBanner: false,
      themeMode: preferences.themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeAnimationDuration: preferences.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 280),
      themeAnimationCurve: Curves.easeOutCubic,
      navigatorObservers: [FirebaseAnalyticsObserver(analytics: _analytics)],
      builder: (context, child) {
        return Stack(
          children: [
            Positioned.fill(child: child ?? const SizedBox.shrink()),
            Align(
              alignment: Alignment.topCenter,
              child: ConnectionBanner(isOnline: isOnline),
            ),
          ],
        );
      },
      home: authState.when(
        data: (user) {
          if (user == null) {
            return const AuthScreen();
          }
          return const ChatsHomeScreen();
        },
        loading: () => const Scaffold(body: LoadingIndicator()),
        error: (error, stackTrace) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Authentication state error: $error',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
