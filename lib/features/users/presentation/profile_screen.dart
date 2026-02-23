import 'package:chat/core/errors/firebase_error_mapper.dart';
import 'package:chat/core/firebase/firebase_providers.dart';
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
      await ref.read(usersRepositoryProvider).updateProfile(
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

  Future<void> _logout() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (_) {
      _showMessage('Logout failed. Please try again.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentAppUserProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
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
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          label: 'Profile avatar',
                          child: Center(
                            child: InitialAvatar(
                              name: user.displayName,
                              radius: 34,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('Email: ${user.email}'),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _displayNameController,
                          decoration: const InputDecoration(
                            labelText: 'Display name',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _usernameController,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            prefixText: '@',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _bioController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Bio',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _lastSeenVisibility,
                          items: const [
                            DropdownMenuItem(
                              value: 'everyone',
                              child: Text('Last seen: Everyone'),
                            ),
                            DropdownMenuItem(
                              value: 'nobody',
                              child: Text('Last seen: Nobody'),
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
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_isSaving)
                          const LoadingIndicator()
                        else
                          FilledButton(
                            onPressed: _save,
                            child: const Text('Save profile'),
                          ),
                        OutlinedButton(
                          onPressed: _logout,
                          child: const Text('Logout'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}


