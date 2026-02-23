import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/presentation/chats_home_screen.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Chats screen shows empty state CTA', (tester) async {
    final user = AppUser(
      uid: 'u1',
      email: 'u1@test.com',
      displayName: 'User One',
      username: 'user_one',
      usernameLower: 'user_one',
      bio: '',
      lastSeenVisibility: 'everyone',
      isOnline: true,
      fcmTokens: const <String>[],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      lastSeenAt: DateTime.now(),
      displayNameLower: 'user one',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) => Stream.value(user)),
          chatsForCurrentUserProvider.overrideWith(
            (ref) => Stream.value(const <ChatThread>[]),
          ),
        ],
        child: const MaterialApp(home: ChatsHomeScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No chats yet'), findsOneWidget);
    expect(find.text('Start new chat'), findsOneWidget);
  });
}
