import 'dart:math';

import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ChatRepository {
  ChatRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _chats {
    return _firestore.collection('chats');
  }

  String buildChatId(String uid1, String uid2) {
    return buildDeterministicChatId(uid1, uid2);
  }

  Future<String> ensureChat({
    required AppUser currentUser,
    required AppUser peerUser,
  }) async {
    final chatId = buildChatId(currentUser.uid, peerUser.uid);
    final chatDoc = _chats.doc(chatId);

    await chatDoc.set({
      'participants': [currentUser.uid, peerUser.uid],
      'participantNames': {
        currentUser.uid: currentUser.displayName,
        peerUser.uid: peerUser.displayName,
      },
      'lastMessage': '',
      'lastMessageSenderId': '',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'unreadByUser': {
        currentUser.uid: 0,
        peerUser.uid: 0,
      },
    }, SetOptions(merge: true));

    return chatId;
  }

  Stream<List<ChatThread>> watchChatsForUser(String uid) {
    return _chats
        .where('participants', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map(ChatThread.fromDoc).toList();
    });
  }

  Stream<ChatThread?> watchChat(String chatId) {
    return _chats.doc(chatId).snapshots().map((doc) {
      if (!doc.exists) {
        return null;
      }
      return ChatThread.fromDoc(doc);
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchRecentMessageSnapshots({
    required String chatId,
    int limit = 25,
  }) {
    return _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  Future<MessagePage> fetchMessagesPage({
    required String chatId,
    QueryDocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = 25,
  }) async {
    Query<Map<String, dynamic>> query = _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(limit);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.get();
    return MessagePage(
      messages: snapshot.docs.map(ChatMessage.fromDoc).toList(),
      lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : startAfter,
      hasMore: snapshot.docs.length == limit,
    );
  }

  Future<List<ChatMessage>> searchMessages({
    required String chatId,
    required String query,
    int scanLimit = 200,
  }) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return <ChatMessage>[];
    }

    final snapshot = await _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(scanLimit)
        .get();

    return snapshot.docs
        .map(ChatMessage.fromDoc)
        .where((message) => message.searchText.contains(normalized))
        .toList();
  }

  Future<void> sendMessage({
    required String chatId,
    required MessageDraft draft,
    required AppUser sender,
    required AppUser receiver,
  }) async {
    final trimmed = draft.text.trim();
    if (trimmed.isEmpty) {
      return;
    }

    final messageRef = _chats.doc(chatId).collection('messages').doc();

    final batch = _firestore.batch();
    batch.set(messageRef, {
      'text': trimmed,
      'searchText': trimmed.toLowerCase(),
      'senderId': sender.uid,
      'senderName': sender.displayName,
      'recipientUid': receiver.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'editedAt': null,
      'version': 1,
      'replyToMessageId': draft.replyToMessageId,
      'replyToText': draft.replyToText,
      'replyToSenderName': draft.replyToSenderName,
      'forwardedFromName': draft.forwardedFromName,
      'forwardedFromChatId': draft.forwardedFromChatId,
      'statusByUser': {
        sender.uid: 'sent',
        receiver.uid: 'delivered',
      },
      'deletedFor': <String>[],
    });

    batch.set(_chats.doc(chatId), {
      'participants': [sender.uid, receiver.uid],
      'participantNames': {
        sender.uid: sender.displayName,
        receiver.uid: receiver.displayName,
      },
      'lastMessage': trimmed,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageSenderId': sender.uid,
      'updatedAt': FieldValue.serverTimestamp(),
      'unreadByUser': {
        sender.uid: 0,
        receiver.uid: FieldValue.increment(1),
      },
    }, SetOptions(merge: true));

    await batch.commit();
  }

  Future<void> forwardMessage({
    required String sourceChatId,
    required ChatMessage sourceMessage,
    required String targetChatId,
    required AppUser sender,
    required AppUser receiver,
  }) async {
    final original = sourceMessage.text.trim();
    if (original.isEmpty) {
      return;
    }

    await sendMessage(
      chatId: targetChatId,
      draft: MessageDraft(
        text: original,
        forwardedFromName: sourceMessage.senderName,
        forwardedFromChatId: sourceChatId,
      ),
      sender: sender,
      receiver: receiver,
    );
  }

  Future<void> updateTyping({
    required String chatId,
    required String uid,
    required bool isTyping,
  }) async {
    await _chats.doc(chatId).collection('typing').doc(uid).set({
      'uid': uid,
      'isTyping': isTyping,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<bool> watchPeerTyping({
    required String chatId,
    required String peerUid,
  }) {
    return _chats.doc(chatId).collection('typing').doc(peerUid).snapshots().map(
      (doc) {
        final data = doc.data();
        if (data == null) {
          return false;
        }
        final isTyping = data['isTyping'] as bool? ?? false;
        final updatedAt = data['updatedAt'];
        if (!isTyping || updatedAt is! Timestamp) {
          return false;
        }

        final age = DateTime.now().difference(updatedAt.toDate());
        return age.inSeconds <= 8;
      },
    );
  }

  Future<void> markChatSeen({
    required String chatId,
    required String currentUid,
    required String peerUid,
  }) async {
    final messageQuery = await _chats
        .doc(chatId)
        .collection('messages')
        .where('senderId', isEqualTo: peerUid)
        .orderBy('createdAt', descending: true)
        .limit(80)
        .get();

    final batch = _firestore.batch();
    for (final doc in messageQuery.docs) {
      batch.update(doc.reference, {'statusByUser.$currentUid': 'seen'});
    }

    batch.set(_chats.doc(chatId), {
      'unreadByUser': {currentUid: 0},
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
  }

  Future<void> markChatDelivered({
    required String chatId,
    required String currentUid,
    required String peerUid,
  }) async {
    final messageQuery = await _chats
        .doc(chatId)
        .collection('messages')
        .where('senderId', isEqualTo: peerUid)
        .orderBy('createdAt', descending: true)
        .limit(80)
        .get();

    final batch = _firestore.batch();
    for (final doc in messageQuery.docs) {
      final status = (doc.data()['statusByUser'] as Map<String, dynamic>? ??
          <String, dynamic>{})[currentUid];
      if (status == null || status == 'sent') {
        batch.update(doc.reference, {'statusByUser.$currentUid': 'delivered'});
      }
    }

    await batch.commit();
  }

  Future<void> editMessage({
    required String chatId,
    required String messageId,
    required String editorUid,
    required String newText,
  }) async {
    final trimmed = newText.trim();
    if (trimmed.isEmpty) {
      return;
    }

    final messageRef = _chats.doc(chatId).collection('messages').doc(messageId);
    final messageDoc = await messageRef.get();
    final data = messageDoc.data();
    if (!messageDoc.exists || data == null) {
      return;
    }

    if (data['senderId'] != editorUid) {
      return;
    }

    final currentVersion = max((data['version'] as num?)?.toInt() ?? 1, 1);

    await messageRef.update({
      'text': trimmed,
      'searchText': trimmed.toLowerCase(),
      'editedAt': FieldValue.serverTimestamp(),
      'version': currentVersion + 1,
    });

    await _chats.doc(chatId).set({
      'lastMessage': trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteForMe({
    required String chatId,
    required String messageId,
    required String requesterUid,
  }) async {
    await _chats.doc(chatId).collection('messages').doc(messageId).update({
      'deletedFor': FieldValue.arrayUnion([requesterUid]),
      'editedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteForEveryone({
    required String chatId,
    required String messageId,
    required String requesterUid,
    required List<String> participants,
    Duration maxWindow = const Duration(minutes: 15),
  }) async {
    final messageRef = _chats.doc(chatId).collection('messages').doc(messageId);
    final messageDoc = await messageRef.get();
    final data = messageDoc.data();
    if (!messageDoc.exists || data == null) {
      return;
    }

    if (data['senderId'] != requesterUid) {
      return;
    }

    final createdAt = data['createdAt'];
    if (createdAt is Timestamp) {
      final age = DateTime.now().difference(createdAt.toDate());
      if (age > maxWindow) {
        return;
      }
    }

    await messageRef.update({
      'text': '',
      'searchText': '',
      'editedAt': FieldValue.serverTimestamp(),
      'deletedFor': participants,
    });

    await _chats.doc(chatId).set({
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

String buildDeterministicChatId(String uid1, String uid2) {
  if (uid1.compareTo(uid2) < 0) {
    return '${uid1}_$uid2';
  }
  return '${uid2}_$uid1';
}
