import 'dart:async';

import 'package:chat/core/errors/firebase_error_mapper.dart';
import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/presentation/widgets/chat_message_bubble.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/shared/widgets/loading_indicator.dart';
import 'package:chat/shared/widgets/skeleton_box.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  final _scrollController = ScrollController();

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
    _scrollController.addListener(_onScroll);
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
    _scrollController.dispose();
    super.dispose();
  }

  void _subscribeRecentMessages() {
    _recentSubscription = ref
        .read(chatRepositoryProvider)
        .watchRecentMessageSnapshots(chatId: widget.chatId, limit: _pageSize)
        .listen((snapshot) {
      final recentMessages = snapshot.docs.map(ChatMessage.fromDoc).toList();

      if (snapshot.docs.isNotEmpty) {
        _lastDocument = snapshot.docs.last;
      }
      _hasMore = snapshot.docs.length >= _pageSize;

      final previousCount = _messages.length;
      final recentIds = recentMessages.map((item) => item.messageId).toSet();
      final olderWithoutRecent = _messages
          .where((item) => !recentIds.contains(item.messageId))
          .toList();

      final merged = <ChatMessage>[...olderWithoutRecent, ...recentMessages];
      merged.sort((a, b) {
        final first = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final second = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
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
        final shouldScroll = _isNearBottom() ||
            _messages.last.senderId == widget.currentUser.uid;
        if (shouldScroll) {
          _scrollToBottom();
        }
      }
    });
  }

  bool _isNearBottom() {
    if (!_scrollController.hasClients) {
      return true;
    }
    final remaining =
        _scrollController.position.maxScrollExtent - _scrollController.offset;
    return remaining < 120;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    if (_scrollController.position.pixels <= 160) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) {
      return;
    }

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final page = await ref.read(chatRepositoryProvider).fetchMessagesPage(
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
          .toList()
          .reversed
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
      await ref.read(chatRepositoryProvider).markChatSeen(
            chatId: widget.chatId,
            currentUid: widget.currentUser.uid,
            peerUid: widget.peerUser.uid,
          );
    } catch (_) {
      // Keep silent for background status sync.
    }
  }

  Future<void> _markDelivered() async {
    try {
      await ref.read(chatRepositoryProvider).markChatDelivered(
            chatId: widget.chatId,
            currentUid: widget.currentUser.uid,
            peerUid: widget.peerUser.uid,
          );
    } catch (_) {
      // Keep silent for background status sync.
    }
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
      await ref.read(chatRepositoryProvider).updateTyping(
            chatId: widget.chatId,
            uid: widget.currentUser.uid,
            isTyping: isTyping,
          );
    } catch (_) {
      // Ignore typing update failures.
    }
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
        await ref.read(chatRepositoryProvider).editMessage(
              chatId: widget.chatId,
              messageId: _editingMessageId!,
              editorUid: widget.currentUser.uid,
              newText: text,
            );
      } else {
        await ref.read(chatRepositoryProvider).sendMessage(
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

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.reply),
                title: const Text('Reply'),
                onTap: () => Navigator.of(context).pop('reply'),
              ),
              ListTile(
                leading: const Icon(Icons.forward),
                title: const Text('Forward'),
                onTap: () => Navigator.of(context).pop('forward'),
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copy'),
                onTap: () => Navigator.of(context).pop('copy'),
              ),
              if (message.senderId == widget.currentUser.uid)
                ListTile(
                  leading: const Icon(Icons.edit),
                  title: const Text('Edit'),
                  onTap: () => Navigator.of(context).pop('edit'),
                ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete for me'),
                onTap: () => Navigator.of(context).pop('delete_me'),
              ),
              if (message.senderId == widget.currentUser.uid)
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined),
                  title: const Text('Delete for everyone'),
                  onTap: () => Navigator.of(context).pop('delete_everyone'),
                ),
            ],
          ),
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
      await ref.read(chatRepositoryProvider).deleteForMe(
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
      await ref.read(chatRepositoryProvider).deleteForEveryone(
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
    final chats = ref.read(chatsForCurrentUserProvider).value ?? const <ChatThread>[];
    final available = chats.where((item) => item.chatId != widget.chatId).toList();

    if (available.isEmpty) {
      _showInfo('No other chats available for forwarding.');
      return;
    }

    final target = await showModalBottomSheet<ChatThread>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: ListView.builder(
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
                subtitle: Text(chat.lastMessage.isEmpty ? 'No messages yet' : chat.lastMessage),
                onTap: () => Navigator.of(context).pop(chat),
              );
            },
          ),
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

    final targetPeer = await ref.read(usersRepositoryProvider).getUser(targetPeerUid);
    if (targetPeer == null) {
      _showError('Target user not found for forwarding.');
      return;
    }

    try {
      await ref.read(chatRepositoryProvider).forwardMessage(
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
      final remoteResults = await ref.read(chatRepositoryProvider).searchMessages(
            chatId: widget.chatId,
            query: query,
          );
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
            final second = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return first.compareTo(second);
          });
      });
    } catch (_) {
      // Search fallback remains local.
    }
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showInfo(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.peerUser.displayName),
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
        actions: [
          IconButton(
            onPressed: _toggleSearchMode,
            icon: Icon(_isSearchMode ? Icons.close : Icons.search),
            tooltip: 'Search in chat',
          ),
        ],
        bottom: _isSearchMode
            ? PreferredSize(
                preferredSize: const Size.fromHeight(58),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Search messages',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              children: [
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
                          : Column(
                              children: [
                                if (_isLoadingMore)
                                  const LinearProgressIndicator(minHeight: 2),
                                Expanded(
                                  child: ListView.builder(
                                    controller: _scrollController,
                                    itemCount: visibleMessages.length,
                                    itemBuilder: (context, index) {
                                      final message = visibleMessages[index];
                                      final previousMessage =
                                          index > 0 ? visibleMessages[index - 1] : null;
                                      final showDateHeader = previousMessage == null ||
                                          !_isSameDay(
                                            previousMessage.createdAt,
                                            message.createdAt,
                                          );
                                      final isMine =
                                          message.senderId == widget.currentUser.uid;

                                      return Column(
                                        children: [
                                          if (showDateHeader)
                                            Container(
                                              alignment: Alignment.center,
                                              padding: const EdgeInsets.symmetric(
                                                vertical: 8,
                                              ),
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .surfaceContainerHighest,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 6,
                                                  ),
                                                  child: Text(
                                                    _formatDateHeader(
                                                      message.createdAt,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ChatMessageBubble(
                                            message: message,
                                            isMine: isMine,
                                            currentUid: widget.currentUser.uid,
                                            peerUid: widget.peerUser.uid,
                                            onLongPress: () =>
                                                _showMessageActions(message),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                ),
                typingAsync.when(
                  data: (isTyping) => isTyping
                      ? Padding(
                          padding: const EdgeInsets.only(left: 12, bottom: 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text('${widget.peerUser.displayName} is typing...'),
                          ),
                        )
                      : const SizedBox.shrink(),
                  loading: () => const SizedBox.shrink(),
                  error: (error, stackTrace) => const SizedBox.shrink(),
                ),
                if (_replyingTo != null)
                  _ReplyPreview(
                    senderName: _replyingTo!.senderName,
                    text: _replyingTo!.text,
                    onCancel: () {
                      setState(() {
                        _replyingTo = null;
                      });
                    },
                  ),
                if (_editingMessageId != null)
                  Container(
                    width: double.infinity,
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        const Expanded(child: Text('Editing message')),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _editingMessageId = null;
                              _textController.clear();
                            });
                          },
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          label: 'Message input',
                          child: TextField(
                            controller: _textController,
                            onChanged: _onTextChanged,
                            textInputAction: TextInputAction.send,
                            minLines: 1,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText: 'Type a message',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => _sendOrEdit(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _isSending
                          ? const SizedBox(
                              width: 42,
                              height: 42,
                              child: LoadingIndicator(),
                            )
                          : FilledButton(
                              onPressed: _sendOrEdit,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(52, 52),
                                padding: EdgeInsets.zero,
                              ),
                              child: const Icon(Icons.send),
                            ),
                    ],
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

  bool _isSameDay(DateTime? first, DateTime? second) {
    if (first == null || second == null) {
      return false;
    }
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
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
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to $senderName',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
