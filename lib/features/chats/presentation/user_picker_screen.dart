import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/users/data/app_user.dart';
import 'package:chat/shared/theme/app_tokens.dart';
import 'package:chat/shared/widgets/app_search_field.dart';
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
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Search users by name',
              onChanged: (_) => setState(() => _refreshTick = 0),
            ),
          ),
          Expanded(
            child: usersAsync.when(
              loading: () => ListView.builder(
                itemCount: 10,
                itemBuilder: (context, index) {
                  return const ListTile(
                    leading: SkeletonBox(
                      height: 44,
                      width: 44,
                      borderRadius: 22,
                    ),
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
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 42),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Could not load users:\n$error',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: () => setState(() => _refreshTick++),
                        icon: const Icon(Icons.refresh_rounded),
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
                return ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return Semantics(
                      label: 'Open chat with ${user.displayName}',
                      button: true,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 2,
                        ),
                        leading: InitialAvatar(
                          name: user.displayName,
                          radius: 22,
                        ),
                        title: Text(user.displayName),
                        subtitle: Text(user.email),
                        trailing: const Icon(Icons.chevron_right_rounded),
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
