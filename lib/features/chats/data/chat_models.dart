import 'package:cloud_firestore/cloud_firestore.dart';

class ChatThread {
  const ChatThread({
    required this.chatId,
    required this.participants,
    required this.participantNames,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.lastMessageSenderId,
    required this.createdAt,
    required this.updatedAt,
    required this.unreadByUser,
  });

  final String chatId;
  final List<String> participants;
  final Map<String, String> participantNames;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String lastMessageSenderId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Map<String, int> unreadByUser;

  factory ChatThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    DateTime? parseDate(Object? value) {
      if (value is Timestamp) {
        return value.toDate();
      }
      return null;
    }

    final namesRaw =
        data['participantNames'] as Map<String, dynamic>? ??
        <String, dynamic>{};
    final unreadRaw =
        data['unreadByUser'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return ChatThread(
      chatId: doc.id,
      participants: (data['participants'] as List<dynamic>? ?? <dynamic>[])
          .map((item) => item.toString())
          .toList(),
      participantNames: namesRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
      lastMessage: data['lastMessage'] as String? ?? '',
      lastMessageAt: parseDate(data['lastMessageAt']),
      lastMessageSenderId: data['lastMessageSenderId'] as String? ?? '',
      createdAt: parseDate(data['createdAt']),
      updatedAt: parseDate(data['updatedAt']),
      unreadByUser: unreadRaw.map(
        (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
      ),
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.messageId,
    required this.text,
    required this.senderId,
    required this.senderName,
    required this.createdAt,
    required this.editedAt,
    required this.version,
    required this.statusByUser,
    required this.deletedFor,
    required this.replyToMessageId,
    required this.replyToText,
    required this.replyToSenderName,
    required this.forwardedFromName,
    required this.forwardedFromChatId,
    required this.searchText,
  });

  final String messageId;
  final String text;
  final String senderId;
  final String senderName;
  final DateTime? createdAt;
  final DateTime? editedAt;
  final int version;
  final Map<String, String> statusByUser;
  final List<String> deletedFor;
  final String? replyToMessageId;
  final String? replyToText;
  final String? replyToSenderName;
  final String? forwardedFromName;
  final String? forwardedFromChatId;
  final String searchText;

  bool isDeletedFor(String uid) {
    return deletedFor.contains(uid);
  }

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    DateTime? parseDate(Object? value) {
      if (value is Timestamp) {
        return value.toDate();
      }
      return null;
    }

    final statusRaw =
        data['statusByUser'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return ChatMessage(
      messageId: doc.id,
      text: data['text'] as String? ?? '',
      senderId: data['senderId'] as String? ?? '',
      senderName: data['senderName'] as String? ?? 'Unknown',
      createdAt: parseDate(data['createdAt']),
      editedAt: parseDate(data['editedAt']),
      version: (data['version'] as num?)?.toInt() ?? 1,
      statusByUser: statusRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
      deletedFor: (data['deletedFor'] as List<dynamic>? ?? <dynamic>[])
          .map((item) => item.toString())
          .toList(),
      replyToMessageId: data['replyToMessageId'] as String?,
      replyToText: data['replyToText'] as String?,
      replyToSenderName: data['replyToSenderName'] as String?,
      forwardedFromName: data['forwardedFromName'] as String?,
      forwardedFromChatId: data['forwardedFromChatId'] as String?,
      searchText: data['searchText'] as String? ?? '',
    );
  }
}

class MessagePage {
  const MessagePage({
    required this.messages,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<ChatMessage> messages;
  final QueryDocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

class MessageDraft {
  const MessageDraft({
    required this.text,
    this.replyToMessageId,
    this.replyToText,
    this.replyToSenderName,
    this.forwardedFromName,
    this.forwardedFromChatId,
  });

  final String text;
  final String? replyToMessageId;
  final String? replyToText;
  final String? replyToSenderName;
  final String? forwardedFromName;
  final String? forwardedFromChatId;
}
