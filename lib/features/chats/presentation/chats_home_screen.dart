import 'package:chat/core/errors/firebase_error_mapper.dart';
import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/features/chats/presentation/chat_detail_screen.dart';
import 'package:chat/features/chats/presentation/user_picker_screen.dart';
import 'package:chat/features/chats/presentation/widgets/chat_list_tile.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/features/users/presentation/profile_screen.dart';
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
    );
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
      final chatId = await ref.read(chatRepositoryProvider).ensureChat(
            currentUser: currentUser,
            peerUser: selectedUser,
          );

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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mapFirebaseErrorCode(error.code)),
        ),
      );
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
        title: const Text('Chats'),
        actions: [
          IconButton(
            onPressed: _openProfile,
            icon: const Icon(Icons.person),
            tooltip: 'Profile',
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
            child: FloatingActionButton.extended(
              onPressed: () => _openNewChat(user),
              icon: const Icon(Icons.add_comment),
              label: const Text('New chat'),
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

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                children: [
                  ListTile(
                    leading: InitialAvatar(name: currentUser.displayName),
                    title: Text(currentUser.displayName),
                    subtitle: Text('@${currentUser.username}'),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search existing chats',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  Expanded(
                    child: chatsAsync.when(
                      loading: () => ListView.builder(
                        itemCount: 8,
                        itemBuilder: (context, index) {
                          return const ListTile(
                            leading: SkeletonBox(height: 40, width: 40),
                            title: SkeletonBox(height: 12, width: 180),
                            subtitle: Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: SkeletonBox(height: 10, width: 220),
                            ),
                          );
                        },
                      ),
                      error: (error, stackTrace) =>
                          Center(child: Text('Error: $error')),
                      data: (chats) {
                        final filtered = chats.where((chat) {
                          final peerName =
                              _peerName(chat, currentUser.uid).toLowerCase();
                          return peerName.contains(query);
                        }).toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    query.isEmpty ? 'No chats yet' : 'No chats found',
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                  const SizedBox(height: 10),
                                  FilledButton.icon(
                                    onPressed: () => _openNewChat(currentUser),
                                    icon: const Icon(Icons.add_comment),
                                    label: const Text('Start new chat'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (context, index) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final chat = filtered[index];
                            final peerUid = _peerUid(chat, currentUser.uid);
                            final peerName = _peerName(chat, currentUser.uid);
                            final unread = chat.unreadByUser[currentUser.uid] ?? 0;

                            return ChatListTile(
                              chat: chat,
                              currentUid: currentUser.uid,
                              peerName: peerName,
                              unreadCount: unread,
                              onTap: () {
                                final peerUser = AppUser(
                                  uid: peerUid,
                                  email: '',
                                  displayName: peerName,
                                  username: peerName.toLowerCase().replaceAll(' ', '_'),
                                  usernameLower:
                                      peerName.toLowerCase().replaceAll(' ', '_'),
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
                            );
                          },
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
    return chat.participants.firstWhere((uid) => uid != currentUid,
        orElse: () => currentUid);
  }

  String _peerName(ChatThread chat, String currentUid) {
    final peerId = _peerUid(chat, currentUid);
    return chat.participantNames[peerId] ?? 'Unknown';
  }
}
