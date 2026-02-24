import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/presentation/widgets/chat_message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Chat message bubble renders edited version', (tester) async {
    final message = ChatMessage(
      messageId: 'm1',
      text: 'Hello',
      senderId: 'u1',
      senderName: 'User One',
      createdAt: DateTime.now(),
      editedAt: DateTime.now(),
      version: 2,
      statusByUser: const {'u1': 'sent', 'u2': 'seen'},
      deletedFor: const <String>[],
      replyToMessageId: null,
      replyToText: null,
      replyToSenderName: null,
      forwardedFromName: null,
      forwardedFromChatId: null,
      searchText: 'hello',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatMessageBubble(
            message: message,
            isMine: true,
            currentUid: 'u1',
            peerUid: 'u2',
            index: 0,
            onLongPress: () {},
          ),
        ),
      ),
    );

    expect(find.textContaining('edited'), findsOneWidget);
  });
}
