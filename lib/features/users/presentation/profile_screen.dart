import 'package:chat/core/errors/firebase_error_mapper.dart';
import 'package:chat/core/firebase/firebase_providers.dart';
import 'package:chat/features/users/presentation/settings_screen.dart';
import 'package:chat/shared/theme/app_tokens.dart';
import 'package:chat/shared/widgets/initial_avatar.dart';
import 'package:chat/shared/widgets/loading_indicator.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();

  bool _isSaving = false;
  bool _initialized = false;
  String _lastSeenVisibility = 'everyone';

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = ref.read(currentAppUserProvider).value;
    if (user == null) {
      return;
    }

    final name = _displayNameController.text.trim();
    final username = _usernameController.text.trim().replaceAll('@', '');
    final bio = _bioController.text.trim();

    if (name.length < 2) {
      _showMessage('Display name must be at least 2 characters.');
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9_\.]{3,24}$').hasMatch(username)) {
      _showMessage('Username must be 3-24 chars: letters, numbers, _ or .');
      return;
    }
    if (bio.length > 160) {
      _showMessage('Bio must be 160 characters or less.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await ref
          .read(usersRepositoryProvider)
          .updateProfile(
            uid: user.uid,
            displayName: name,
            username: username,
            bio: bio,
            lastSeenVisibility: _lastSeenVisibility,
          );
      await ref.read(firebaseAuthProvider).currentUser?.updateDisplayName(name);
      _showMessage('Profile updated successfully.');
    } on FirebaseFunctionsException catch (error) {
      _showMessage(error.message ?? mapFirebaseErrorCode(error.code));
    } catch (_) {
      _showMessage('Profile update failed. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentAppUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: userAsync.when(
        loading: () => const LoadingIndicator(),
        error: (error, stackTrace) => Center(child: Text('Error: $error')),
        data: (user) {
          if (user == null) {
            return const Center(child: Text('User not found.'));
          }

          if (!_initialized) {
            _displayNameController.text = user.displayName;
            _usernameController.text = user.username;
            _bioController.text = user.bio;
            _lastSeenVisibility = user.lastSeenVisibility;
            _initialized = true;
          }

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Row(
                          children: [
                            Hero(
                              tag: 'profile-avatar',
                              child: InitialAvatar(
                                name: user.displayName,
                                radius: 32,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.displayName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                  Text(
                                    '@${user.username}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    user.email,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Public profile',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextField(
                              controller: _displayNameController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Display name',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextField(
                              controller: _usernameController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Username',
                                prefixText: '@',
                                prefixIcon: Icon(Icons.alternate_email_rounded),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextField(
                              controller: _bioController,
                              maxLines: 3,
                              maxLength: 160,
                              decoration: const InputDecoration(
                                labelText: 'Bio',
                                prefixIcon: Icon(Icons.info_outline_rounded),
                              ),
                            ),
                            DropdownButtonFormField<String>(
                              initialValue: _lastSeenVisibility,
                              items: const [
                                DropdownMenuItem(
                                  value: 'everyone',
                                  child: Text('Last seen visible to everyone'),
                                ),
                                DropdownMenuItem(
                                  value: 'nobody',
                                  child: Text('Hide last seen'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value == null) {
                                  return;
                                }
                                setState(() {
                                  _lastSeenVisibility = value;
                                });
                              },
                              decoration: const InputDecoration(
                                labelText: 'Privacy',
                                prefixIcon: Icon(Icons.privacy_tip_outlined),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            _isSaving
                                ? const LoadingIndicator()
                                : FilledButton.icon(
                                    onPressed: _save,
                                    icon: const Icon(Icons.save_outlined),
                                    label: const Text('Save profile'),
                                  ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
