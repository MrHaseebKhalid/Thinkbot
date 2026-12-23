import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_info.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/dialogs.dart';
import '../../auth/auth_controller.dart';
import '../../chat/chat_controller.dart';
import 'change_password_screen.dart';

/// Account details and actions: name, password, about, sign out, delete.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editName(BuildContext context) async {
    final auth = context.read<AuthController>();
    final name = await showTextPromptDialog(
      context,
      title: 'Your name',
      confirmLabel: 'Save',
      initialValue: auth.user?.displayName ?? '',
      maxLength: Validators.maxNameLength * 2,
    );
    if (name == null || !context.mounted) return;
    final error = Validators.name(name);
    if (error != null) return showAppSnackBar(context, error);
    await _guard(context, () => auth.updateDisplayName(name));
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You can sign back in any time.',
      confirmLabel: 'Log out',
    );
    if (!confirmed || !context.mounted) return;
    final auth = context.read<AuthController>();
    Navigator.of(context).popUntil((route) => route.isFirst);
    await auth.signOut();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final auth = context.read<AuthController>();
    final chat = context.read<ChatController>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete account?',
      message:
          'Your account and every chat will be permanently deleted. '
          'This cannot be undone.',
      confirmLabel: 'Continue',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    final password = await showTextPromptDialog(
      context,
      title: 'Confirm with your password',
      confirmLabel: 'Delete account',
      obscure: true,
      destructive: true,
    );
    if (password == null || !context.mounted) return;

    final navigator = Navigator.of(context);
    final ok = await _guard(
      context,
      () => auth.deleteAccount(
        password: password,
        deleteUserData: chat.deleteAllFor,
      ),
    );
    if (ok) navigator.popUntil((route) => route.isFirst);
  }

  /// Runs [action], showing any failure. Returns `true` on success.
  Future<bool> _guard(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      return true;
    } on AppFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: user == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.surfaceHigh,
                    child: Text(
                      user.initials,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _Section(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: const Text('Name'),
                      subtitle: Text(
                        user.displayName.isEmpty
                            ? 'Add your name'
                            : user.displayName,
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: () => _editName(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.email_outlined),
                      title: const Text('Email'),
                      subtitle: Text(user.email),
                    ),
                  ],
                ),
                _Section(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: const Text('Change password'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChangePasswordScreen(),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('About'),
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: AppInfo.name,
                        applicationVersion: AppInfo.version,
                        applicationLegalese: AppInfo.legalese,
                      ),
                    ),
                  ],
                ),
                _Section(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.logout),
                      title: const Text('Log out'),
                      onTap: auth.isBusy ? null : () => _signOut(context),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      title: const Text(
                        'Delete account',
                        style: TextStyle(color: AppColors.danger),
                      ),
                      onTap: auth.isBusy ? null : () => _deleteAccount(context),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// Rounded card grouping related rows.
class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}
