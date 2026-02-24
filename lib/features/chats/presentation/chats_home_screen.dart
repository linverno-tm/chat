import 'package:chat/core/errors/firebase_error_mapper.dart';
import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/presentation/chat_detail_screen.dart';
import 'package:chat/features/chats/presentation/user_picker_screen.dart';
import 'package:chat/features/chats/presentation/widgets/chat_list_tile.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/features/users/presentation/profile_screen.dart';
import 'package:chat/shared/theme/app_tokens.dart';
import 'package:chat/shared/widgets/app_search_field.dart';
import 'package:chat/shared/widgets/initial_avatar.dart';
import 'package:chat/shared/widgets/loading_indicator.dart';
import 'package:chat/shared/widgets/skeleton_box.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatsHomeScreen extends ConsumerStatefulWidget {
  const ChatsHomeScreen({super.key});

  @override
  ConsumerState<ChatsHomeScreen> createState() => _ChatsHomeScreenState();
}

class _ChatsHomeScreenState extends ConsumerState<ChatsHomeScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  Future<void> _refreshChats() async {
    ref.invalidate(chatsForCurrentUserProvider);
    await Future<void>.delayed(const Duration(milliseconds: 320));
  }

  Future<void> _openNewChat(AppUser currentUser) async {
    final selectedUser = await showModalBottomSheet<AppUser>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) {
        return FractionallySizedBox(
          heightFactor: 0.92,
          child: UserPickerScreen(currentUser: currentUser),
        );
      },
    );

    if (!mounted || selectedUser == null) {
      return;
    }

    try {
      final chatId = await ref
          .read(chatRepositoryProvider)
          .ensureChat(currentUser: currentUser, peerUser: selectedUser);

      if (!mounted) {
        return;
      }

      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatDetailScreen(
            chatId: chatId,
            currentUser: currentUser,
            peerUser: selectedUser,
            participants: [currentUser.uid, selectedUser.uid],
          ),
        ),
      );
    } on FirebaseException catch (error, stackTrace) {
      debugPrint(
        'createOrOpenChat firebase error: ${error.code} | ${error.message}',
      );
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mapFirebaseErrorCode(error.code))));
    } catch (error, stackTrace) {
      debugPrint('createOrOpenChat error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not create or open chat.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentAppUserProvider);
    final chatsAsync = ref.watch(chatsForCurrentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            onPressed: _openProfile,
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Profile and settings',
          ),
        ],
      ),
      floatingActionButton: currentUserAsync.when(
        data: (user) {
          if (user == null) {
            return null;
          }
          return Semantics(
            label: 'Start new chat',
            button: true,
            child: FloatingActionButton.extended(
              onPressed: () => _openNewChat(user),
              icon: const Icon(Icons.edit_square),
              label: const Text('Compose'),
            ),
          );
        },
        error: (error, stackTrace) => null,
        loading: () => null,
      ),
      body: currentUserAsync.when(
        loading: () => const LoadingIndicator(),
        error: (error, stackTrace) => Center(child: Text('Error: $error')),
        data: (currentUser) {
          if (currentUser == null) {
            return const Center(child: Text('Profile loading failed.'));
          }

          final query = _searchController.text.trim().toLowerCase();
          final layoutMax = MediaQuery.sizeOf(context).width > 1100
              ? 980.0
              : 820.0;

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: layoutMax),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                    child: Row(
                      children: [
                        InitialAvatar(
                          name: currentUser.displayName,
                          radius: 22,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentUser.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '@${currentUser.username}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: AppSearchField(
                      controller: _searchController,
                      hintText: 'Search chats',
                      semanticLabel: 'Search existing chats',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  Expanded(
                    child: chatsAsync.when(
                      loading: () => _LoadingChatList(),
                      error: (error, stackTrace) => _ChatsErrorState(
                        message: '$error',
                        onRetry: _refreshChats,
                      ),
                      data: (chats) {
                        final filtered = chats.where((chat) {
                          final peerName = _peerName(
                            chat,
                            currentUser.uid,
                          ).toLowerCase();
                          return peerName.contains(query);
                        }).toList();

                        if (filtered.isEmpty) {
                          return _ChatsEmptyState(
                            hasQuery: query.isNotEmpty,
                            onAction: () => _openNewChat(currentUser),
                          );
                        }

                        return RefreshIndicator.adaptive(
                          onRefresh: _refreshChats,
                          child: ListView.builder(
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final chat = filtered[index];
                              final peerUid = _peerUid(chat, currentUser.uid);
                              final peerName = _peerName(chat, currentUser.uid);
                              final unread =
                                  chat.unreadByUser[currentUser.uid] ?? 0;

                              return RepaintBoundary(
                                child: ChatListTile(
                                  chat: chat,
                                  currentUid: currentUser.uid,
                                  peerName: peerName,
                                  unreadCount: unread,
                                  onTap: () {
                                    final peerUser = AppUser(
                                      uid: peerUid,
                                      email: '',
                                      displayName: peerName,
                                      username: peerName
                                          .toLowerCase()
                                          .replaceAll(' ', '_'),
                                      usernameLower: peerName
                                          .toLowerCase()
                                          .replaceAll(' ', '_'),
                                      bio: '',
                                      lastSeenVisibility: 'everyone',
                                      isOnline: false,
                                      fcmTokens: const <String>[],
                                      createdAt: null,
                                      updatedAt: null,
                                      lastSeenAt: null,
                                      displayNameLower: peerName.toLowerCase(),
                                    );

                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ChatDetailScreen(
                                          chatId: chat.chatId,
                                          currentUser: currentUser,
                                          peerUser: peerUser,
                                          participants: chat.participants,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _peerUid(ChatThread chat, String currentUid) {
    return chat.participants.firstWhere(
      (uid) => uid != currentUid,
      orElse: () => currentUid,
    );
  }

  String _peerName(ChatThread chat, String currentUid) {
    final peerId = _peerUid(chat, currentUid);
    return chat.participantNames[peerId] ?? 'Unknown';
  }
}

class _LoadingChatList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: 10,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      itemBuilder: (context, index) {
        return const ListTile(
          leading: SkeletonBox(height: 48, width: 48, borderRadius: 24),
          title: SkeletonBox(height: 12, width: 180),
          subtitle: Padding(
            padding: EdgeInsets.only(top: 8),
            child: SkeletonBox(height: 10, width: 220),
          ),
        );
      },
    );
  }
}

class _ChatsEmptyState extends StatelessWidget {
  const _ChatsEmptyState({required this.hasQuery, required this.onAction});

  final bool hasQuery;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasQuery ? Icons.search_off_rounded : Icons.forum_outlined,
              size: 52,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              hasQuery ? 'No chats found' : 'No chats yet',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              hasQuery
                  ? 'Try another name or clear search.'
                  : 'Start a new conversation to see your chats here.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_comment_rounded),
              label: const Text('Start new chat'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatsErrorState extends StatelessWidget {
  const _ChatsErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Failed to load chats',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
