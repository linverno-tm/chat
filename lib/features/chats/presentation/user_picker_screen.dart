import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/shared/widgets/initial_avatar.dart';
import 'package:chat/shared/widgets/skeleton_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class UserPickerScreen extends ConsumerStatefulWidget {
  const UserPickerScreen({required this.currentUser, super.key});

  final AppUser currentUser;

  @override
  ConsumerState<UserPickerScreen> createState() => _UserPickerScreenState();
}

class _UserPickerScreenState extends ConsumerState<UserPickerScreen> {
  final _searchController = TextEditingController();
  int _refreshTick = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(
      usersSearchProvider(
        UserSearchParams(
          currentUid: widget.currentUser.uid,
          query: _searchController.text,
          refreshKey: _refreshTick,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('New chat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {
                _refreshTick = 0;
              }),
              decoration: const InputDecoration(
                hintText: 'Search users by display name',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: usersAsync.when(
              loading: () => ListView.builder(
                itemCount: 10,
                itemBuilder: (context, index) {
                  return const ListTile(
                    leading: SkeletonBox(height: 40, width: 40),
                    title: SkeletonBox(height: 12, width: 160),
                    subtitle: Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: SkeletonBox(height: 10, width: 220),
                    ),
                  );
                },
              ),
              error: (error, stackTrace) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load users:\n$error',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () {
                          setState(() {
                            _refreshTick++;
                          });
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (users) {
                if (users.isEmpty) {
                  return const Center(child: Text('No users found'));
                }

                return ListView.separated(
                  itemCount: users.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final user = users[index];

                    return Semantics(
                      label: 'Open chat with ${user.displayName}',
                      child: ListTile(
                        leading: InitialAvatar(name: user.displayName),
                        title: Text(user.displayName),
                        subtitle: Text(user.email),
                        onTap: () => Navigator.of(context).pop(user),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
