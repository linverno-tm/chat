import 'dart:async';

import 'package:chat/core/errors/firebase_error_mapper.dart';
import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/presentation/widgets/chat_message_bubble.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/shared/theme/app_tokens.dart';
import 'package:chat/shared/widgets/app_search_field.dart';
import 'package:chat/shared/widgets/loading_indicator.dart';
import 'package:chat/shared/widgets/skeleton_box.dart';
import 'package:chat/shared/widgets/typing_indicator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sticky_grouped_list/sticky_grouped_list.dart';

class ChatDetailScreen extends ConsumerStatefulWidget {
  const ChatDetailScreen({
    required this.chatId,
    required this.currentUser,
    required this.peerUser,
    required this.participants,
    super.key,
  });

  final String chatId;
  final AppUser currentUser;
  final AppUser peerUser;
  final List<String> participants;

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  static const _pageSize = 25;

  final _textController = TextEditingController();
  final _searchController = TextEditingController();
  final _messagesController = GroupedItemScrollController();

  final List<ChatMessage> _messages = <ChatMessage>[];
  List<ChatMessage> _searchResults = <ChatMessage>[];

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _recentSubscription;
  QueryDocumentSnapshot<Map<String, dynamic>>? _lastDocument;

  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  bool _isSending = false;
  bool _isSearchMode = false;

  String? _editingMessageId;
  ChatMessage? _replyingTo;

  Timer? _typingDebounce;
  int _searchVersion = 0;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _subscribeRecentMessages();
    _markDelivered();
    _markSeen();
  }

  @override
  void dispose() {
    _typingDebounce?.cancel();
    _setTyping(false);
    _recentSubscription?.cancel();
    _textController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _subscribeRecentMessages() {
    _recentSubscription = ref
        .read(chatRepositoryProvider)
        .watchRecentMessageSnapshots(chatId: widget.chatId, limit: _pageSize)
        .listen((snapshot) {
          final recentMessages = snapshot.docs
              .map(ChatMessage.fromDoc)
              .toList();

          if (snapshot.docs.isNotEmpty) {
            _lastDocument = snapshot.docs.last;
          }
          _hasMore = snapshot.docs.length >= _pageSize;

          final previousCount = _messages.length;
          final recentIds = recentMessages
              .map((item) => item.messageId)
              .toSet();
          final olderWithoutRecent = _messages
              .where((item) => !recentIds.contains(item.messageId))
              .toList();

          final merged = <ChatMessage>[...olderWithoutRecent, ...recentMessages]
            ..sort((a, b) {
              final first =
                  a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              final second =
                  b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              return first.compareTo(second);
            });

          if (!mounted) {
            return;
          }

          setState(() {
            _messages
              ..clear()
              ..addAll(merged);
            _isInitialLoading = false;
          });

          _recomputeSearchResults();
          _markDelivered();
          _markSeen();

          if (_messages.length > previousCount) {
            _scrollToBottom();
          }
        });
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) {
      return;
    }

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .fetchMessagesPage(
            chatId: widget.chatId,
            startAfter: _lastDocument,
            limit: _pageSize,
          );

      if (!mounted) {
        return;
      }

      final existingIds = _messages.map((message) => message.messageId).toSet();
      final olderMessages = page.messages
          .where((message) => !existingIds.contains(message.messageId))
          .toList();

      setState(() {
        _messages.insertAll(0, olderMessages);
        _lastDocument = page.lastDocument;
        _hasMore = page.hasMore;
      });
      _recomputeSearchResults();
    } on FirebaseException catch (error) {
      _showError(mapFirebaseErrorCode(error.code));
    } catch (_) {
      _showError('Could not load older messages.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  Future<void> _markSeen() async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .markChatSeen(
            chatId: widget.chatId,
            currentUid: widget.currentUser.uid,
            peerUid: widget.peerUser.uid,
          );
    } catch (_) {}
  }

  Future<void> _markDelivered() async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .markChatDelivered(
            chatId: widget.chatId,
            currentUid: widget.currentUser.uid,
            peerUid: widget.peerUser.uid,
          );
    } catch (_) {}
  }

  void _onTextChanged(String value) {
    final hasText = value.trim().isNotEmpty;
    _setTyping(hasText);

    _typingDebounce?.cancel();
    _typingDebounce = Timer(const Duration(milliseconds: 700), () {
      _setTyping(false);
    });
  }

  Future<void> _setTyping(bool isTyping) async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .updateTyping(
            chatId: widget.chatId,
            uid: widget.currentUser.uid,
            isTyping: isTyping,
          );
    } catch (_) {}
  }

  Future<void> _sendOrEdit() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      if (_editingMessageId != null) {
        await ref
            .read(chatRepositoryProvider)
            .editMessage(
              chatId: widget.chatId,
              messageId: _editingMessageId!,
              editorUid: widget.currentUser.uid,
              newText: text,
            );
      } else {
        await ref
            .read(chatRepositoryProvider)
            .sendMessage(
              chatId: widget.chatId,
              draft: MessageDraft(
                text: text,
                replyToMessageId: _replyingTo?.messageId,
                replyToText: _replyingTo?.text,
                replyToSenderName: _replyingTo?.senderName,
              ),
              sender: widget.currentUser,
              receiver: widget.peerUser,
            );
      }

      _textController.clear();
      _editingMessageId = null;
      _replyingTo = null;
      await _setTyping(false);
      _scrollToBottom();
      if (mounted) {
        setState(() {});
      }
    } on FirebaseException catch (error, stackTrace) {
      debugPrint('sendOrEdit firebase error: ${error.code} | ${error.message}');
      debugPrintStack(stackTrace: stackTrace);
      _showError(mapFirebaseErrorCode(error.code));
    } catch (error, stackTrace) {
      debugPrint('sendOrEdit error: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showError('Message action failed.');
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _scrollToBottom() async {
    if (!_messagesController.isAttached || _visibleMessages.isEmpty) {
      return;
    }
    await _messagesController.scrollTo(
      index: _visibleMessages.length - 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      automaticAlignment: false,
      alignment: 1,
    );
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final isMine = message.senderId == widget.currentUser.uid;
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ActionTile(
              icon: Icons.reply_rounded,
              title: 'Reply',
              onTap: () => Navigator.of(context).pop('reply'),
            ),
            _ActionTile(
              icon: Icons.copy_all_outlined,
              title: 'Copy',
              onTap: () => Navigator.of(context).pop('copy'),
            ),
            _ActionTile(
              icon: Icons.forward_to_inbox_outlined,
              title: 'Forward',
              onTap: () => Navigator.of(context).pop('forward'),
            ),
            if (isMine)
              _ActionTile(
                icon: Icons.edit_outlined,
                title: 'Edit',
                onTap: () => Navigator.of(context).pop('edit'),
              ),
            _ActionTile(
              icon: Icons.delete_outline_rounded,
              title: 'Delete for me',
              onTap: () => Navigator.of(context).pop('delete_me'),
            ),
            if (isMine)
              _ActionTile(
                icon: Icons.delete_forever_outlined,
                title: 'Delete for everyone',
                isDestructive: true,
                onTap: () => Navigator.of(context).pop('delete_everyone'),
              ),
            const SizedBox(height: 8),
          ],
        );
      },
    );

    if (!mounted || action == null) {
      return;
    }

    switch (action) {
      case 'reply':
        setState(() {
          _replyingTo = message;
        });
        break;
      case 'forward':
        await _forwardMessage(message);
        break;
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.text));
        _showInfo('Copied to clipboard');
        break;
      case 'edit':
        setState(() {
          _editingMessageId = message.messageId;
          _textController.text = message.text;
        });
        break;
      case 'delete_me':
        await _deleteForMe(message);
        break;
      case 'delete_everyone':
        await _deleteForEveryone(message);
        break;
      default:
        break;
    }
  }

  Future<void> _deleteForMe(ChatMessage message) async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .deleteForMe(
            chatId: widget.chatId,
            messageId: message.messageId,
            requesterUid: widget.currentUser.uid,
          );
    } on FirebaseException catch (error) {
      _showError(mapFirebaseErrorCode(error.code));
    } catch (_) {
      _showError('Delete for me failed.');
    }
  }

  Future<void> _deleteForEveryone(ChatMessage message) async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .deleteForEveryone(
            chatId: widget.chatId,
            messageId: message.messageId,
            requesterUid: widget.currentUser.uid,
            participants: widget.participants,
          );
    } on FirebaseException catch (error) {
      _showError(mapFirebaseErrorCode(error.code));
    } catch (_) {
      _showError('Delete for everyone failed.');
    }
  }

  Future<void> _forwardMessage(ChatMessage message) async {
    final chats =
        ref.read(chatsForCurrentUserProvider).value ?? const <ChatThread>[];
    final available = chats
        .where((item) => item.chatId != widget.chatId)
        .toList();

    if (available.isEmpty) {
      _showInfo('No other chats available for forwarding.');
      return;
    }

    final target = await showModalBottomSheet<ChatThread>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return ListView.builder(
          itemCount: available.length,
          itemBuilder: (context, index) {
            final chat = available[index];
            final peerUid = chat.participants.firstWhere(
              (uid) => uid != widget.currentUser.uid,
              orElse: () => widget.currentUser.uid,
            );
            final peerName = chat.participantNames[peerUid] ?? 'Unknown';
            return ListTile(
              title: Text(peerName),
              subtitle: Text(
                chat.lastMessage.isEmpty ? 'No messages yet' : chat.lastMessage,
              ),
              onTap: () => Navigator.of(context).pop(chat),
            );
          },
        );
      },
    );

    if (!mounted || target == null) {
      return;
    }

    final targetPeerUid = target.participants.firstWhere(
      (uid) => uid != widget.currentUser.uid,
      orElse: () => widget.currentUser.uid,
    );
    final targetPeer = await ref
        .read(usersRepositoryProvider)
        .getUser(targetPeerUid);
    if (targetPeer == null) {
      _showError('Target user not found for forwarding.');
      return;
    }

    try {
      await ref
          .read(chatRepositoryProvider)
          .forwardMessage(
            sourceChatId: widget.chatId,
            sourceMessage: message,
            targetChatId: target.chatId,
            sender: widget.currentUser,
            receiver: targetPeer,
          );
      _showInfo('Message forwarded');
    } on FirebaseException catch (error) {
      _showError(mapFirebaseErrorCode(error.code));
    } catch (_) {
      _showError('Forward failed.');
    }
  }

  void _toggleSearchMode() {
    setState(() {
      _isSearchMode = !_isSearchMode;
      if (!_isSearchMode) {
        _searchController.clear();
        _searchResults = <ChatMessage>[];
      }
    });
  }

  Future<void> _onSearchChanged() async {
    _recomputeSearchResults();
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      return;
    }

    final currentVersion = ++_searchVersion;
    try {
      final remoteResults = await ref
          .read(chatRepositoryProvider)
          .searchMessages(chatId: widget.chatId, query: query);
      if (!mounted || currentVersion != _searchVersion) {
        return;
      }

      final merged = <String, ChatMessage>{
        for (final message in _searchResults) message.messageId: message,
        for (final message in remoteResults) message.messageId: message,
      };

      setState(() {
        _searchResults = merged.values.toList()
          ..sort((a, b) {
            final first = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final second =
                b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return first.compareTo(second);
          });
      });
    } catch (_) {}
  }

  void _recomputeSearchResults() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() {
        _searchResults = <ChatMessage>[];
      });
      return;
    }

    final local = _messages.where((message) {
      return message.searchText.contains(query) ||
          message.text.toLowerCase().contains(query);
    }).toList();
    setState(() {
      _searchResults = local;
    });
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showInfo(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<ChatMessage> get _visibleMessages {
    final query = _searchController.text.trim();
    if (_isSearchMode && query.isNotEmpty) {
      return _searchResults;
    }
    return _messages;
  }

  @override
  Widget build(BuildContext context) {
    final typingAsync = ref.watch(
      peerTypingProvider(
        PeerTypingParams(chatId: widget.chatId, peerUid: widget.peerUser.uid),
      ),
    );
    final peerAsync = ref.watch(peerUserProvider(widget.peerUser.uid));
    final visibleMessages = _visibleMessages;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Row(
          children: [
            Hero(
              tag: 'avatar-${widget.chatId}',
              child: CircleAvatar(
                radius: 18,
                child: Text(
                  widget.peerUser.displayName.trim().isEmpty
                      ? '?'
                      : widget.peerUser.displayName.trim()[0].toUpperCase(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.peerUser.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    peerAsync.when(
                      data: (peer) => _buildStatusLabel(peer),
                      loading: () => 'Loading status...',
                      error: (error, stackTrace) => 'Status unavailable',
                    ),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _toggleSearchMode,
            icon: Icon(
              _isSearchMode ? Icons.close_rounded : Icons.search_rounded,
            ),
            tooltip: 'Search in chat',
          ),
        ],
        bottom: _isSearchMode
            ? PreferredSize(
                preferredSize: const Size.fromHeight(62),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: AppSearchField(
                    controller: _searchController,
                    hintText: 'Search messages',
                  ),
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              children: [
                if (_hasMore)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: TextButton.icon(
                      onPressed: _isLoadingMore ? null : _loadMore,
                      icon: _isLoadingMore
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.expand_less_rounded),
                      label: const Text('Load older messages'),
                    ),
                  ),
                Expanded(
                  child: _isInitialLoading
                      ? ListView.builder(
                          itemCount: 10,
                          itemBuilder: (context, index) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: SkeletonBox(height: 56, width: 240),
                              ),
                            );
                          },
                        )
                      : visibleMessages.isEmpty
                      ? Center(
                          child: Text(
                            _isSearchMode && _searchController.text.isNotEmpty
                                ? 'No search results'
                                : 'No messages yet',
                          ),
                        )
                      : StickyGroupedListView<ChatMessage, DateTime>(
                          elements: visibleMessages,
                          itemScrollController: _messagesController,
                          order: StickyGroupedListOrder.ASC,
                          floatingHeader: true,
                          stickyHeaderBackgroundColor: Theme.of(
                            context,
                          ).colorScheme.surface.withValues(alpha: 0.94),
                          groupBy: (message) {
                            final date = message.createdAt ?? DateTime.now();
                            return DateTime(date.year, date.month, date.day);
                          },
                          groupSeparatorBuilder: (message) => _DateHeader(
                            label: _formatDateHeader(message.createdAt),
                          ),
                          itemBuilder: (context, message) {
                            final index = visibleMessages.indexOf(message);
                            final isMine =
                                message.senderId == widget.currentUser.uid;
                            return ChatMessageBubble(
                              message: message,
                              isMine: isMine,
                              currentUid: widget.currentUser.uid,
                              peerUid: widget.peerUser.uid,
                              onLongPress: () => _showMessageActions(message),
                              index: index,
                            );
                          },
                        ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: typingAsync.when(
                    data: (isTyping) => isTyping
                        ? Padding(
                            key: const ValueKey('typing'),
                            padding: const EdgeInsets.only(left: 14, bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const TypingIndicator(),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${widget.peerUser.displayName} is typing...',
                                  ),
                                ],
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                    loading: () => const SizedBox.shrink(),
                    error: (error, stackTrace) => const SizedBox.shrink(),
                  ),
                ),
                if (_replyingTo != null)
                  _ReplyPreview(
                    senderName: _replyingTo!.senderName,
                    text: _replyingTo!.text,
                    onCancel: () => setState(() => _replyingTo = null),
                  ),
                if (_editingMessageId != null)
                  _EditBanner(
                    onCancel: () {
                      setState(() {
                        _editingMessageId = null;
                        _textController.clear();
                      });
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                  child: _Composer(
                    controller: _textController,
                    onChanged: _onTextChanged,
                    onSend: _sendOrEdit,
                    isSending: _isSending,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _buildStatusLabel(AppUser? peer) {
    if (peer == null) {
      return 'Status unavailable';
    }
    if (peer.isOnline) {
      return 'Online';
    }
    if (peer.lastSeenVisibility == 'nobody') {
      return 'Last seen hidden';
    }

    final seen = peer.lastSeenAt;
    if (seen == null) {
      return 'Last seen unknown';
    }

    final now = DateTime.now();
    final diff = now.difference(seen);
    if (diff.inMinutes < 1) {
      return 'Last seen just now';
    }
    if (diff.inHours < 1) {
      return 'Last seen ${diff.inMinutes}m ago';
    }
    if (diff.inDays < 1) {
      return 'Last seen ${diff.inHours}h ago';
    }
    return 'Last seen ${seen.day}/${seen.month}/${seen.year}';
  }

  String _formatDateHeader(DateTime? date) {
    if (date == null) {
      return 'Unknown date';
    }

    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final difference = normalizedToday.difference(normalizedDate).inDays;

    if (difference == 0) {
      return 'Today';
    }
    if (difference == 1) {
      return 'Yesterday';
    }
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
      ),
    );
  }
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({
    required this.senderName,
    required this.text,
    required this.onCancel,
  });

  final String senderName;
  final String text;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: AppRadius.md,
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to $senderName',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _EditBanner extends StatelessWidget {
  const _EditBanner({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: AppRadius.md,
      ),
      child: Row(
        children: [
          const Expanded(child: Text('Editing message')),
          TextButton(onPressed: onCancel, child: const Text('Cancel')),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.onChanged,
    required this.onSend,
    required this.isSending,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final bool isSending;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lg,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: 'Message input',
                textField: true,
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  textInputAction: TextInputAction.send,
                  minLines: 1,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText: 'Type a message',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onSubmitted: (_) => onSend(),
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: isSending
                  ? const SizedBox(
                      key: ValueKey('loading'),
                      width: 44,
                      height: 44,
                      child: LoadingIndicator(),
                    )
                  : IconButton.filled(
                      key: const ValueKey('send'),
                      onPressed: onSend,
                      icon: const Icon(Icons.send_rounded),
                      tooltip: 'Send',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? Theme.of(context).colorScheme.error : null;
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: color == null ? null : TextStyle(color: color)),
      onTap: onTap,
    );
  }
}
