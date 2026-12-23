import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../data/models/conversation.dart';
import '../../auth/auth_controller.dart';
import '../../profile/screens/profile_screen.dart';
import '../chat_controller.dart';

/// Side drawer with the chat history, a new-chat button and the profile.
class HistoryDrawer extends StatelessWidget {
  const HistoryDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatController>();
    final user = context.watch<AuthController>().user;
    final width = MediaQuery.sizeOf(context).width;

    return ClipRect(
      child: BackdropFilter(
        // Frosted glass over the chat, kept from the original design.
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Drawer(
          width: (width * 0.8).clamp(260, 360),
          backgroundColor: AppColors.surface.withValues(alpha: 0.85),
          shape: const RoundedRectangleBorder(),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.edit_square),
                  title: const Text('New chat', style: TextStyle(fontSize: 17)),
                  onTap: () {
                    chat.startNewChat();
                    Navigator.of(context).pop();
                  },
                ),
                const Divider(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Chats',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                Expanded(
                  child: chat.conversations.isEmpty
                      ? const _EmptyHistory()
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 8),
                          itemCount: chat.conversations.length,
                          itemBuilder: (context, index) {
                            final conversation = chat.conversations[index];
                            return _ConversationTile(
                              conversation: conversation,
                              selected:
                                  conversation.id == chat.activeConversationId,
                            );
                          },
                        ),
                ),
                const Divider(),
                ListTile(
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.surfaceHigh,
                    child: Text(
                      user?.initials ?? '?',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  title: Text(
                    user?.displayName.isNotEmpty == true
                        ? user!.displayName
                        : 'Profile',
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context)
                      ..pop()
                      ..push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProfileScreen(),
                        ),
                      );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Your chats will appear here.',
        style: TextStyle(color: AppColors.textMuted),
      ),
    );
  }
}

enum _ChatAction { rename, delete }

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.selected});

  final Conversation conversation;
  final bool selected;

  Future<void> _rename(BuildContext context) async {
    final chat = context.read<ChatController>();
    final name = await showTextPromptDialog(
      context,
      title: 'Rename chat',
      confirmLabel: 'Rename',
      initialValue: conversation.title,
    );
    if (name != null) await chat.renameConversation(conversation.id, name);
  }

  Future<void> _delete(BuildContext context) async {
    final chat = context.read<ChatController>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete chat?',
      message: '"${conversation.title}" and its messages will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    // Grab the messenger first: this tile is removed once the chat is gone.
    final messenger = ScaffoldMessenger.of(context);
    await chat.deleteConversation(conversation.id);
    messenger.showSnackBar(const SnackBar(content: Text('Chat deleted')));
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      selected: selected,
      selectedTileColor: AppColors.surfaceHigh,
      selectedColor: AppColors.textPrimary,
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      title: AnimatedSwitcher(
        // The AI title replaces "New chat" with a soft fade.
        duration: const Duration(milliseconds: 300),
        // Keep the title left-aligned while it cross-fades.
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        child: Text(
          conversation.title,
          key: ValueKey(conversation.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      onTap: () {
        context.read<ChatController>().openConversation(conversation.id);
        Navigator.of(context).pop();
      },
      onLongPress: () => _rename(context),
      trailing: PopupMenuButton<_ChatAction>(
        tooltip: 'Chat options',
        icon: const Icon(Icons.more_horiz, color: AppColors.textMuted),
        color: AppColors.surfaceRaised,
        onSelected: (action) => switch (action) {
          _ChatAction.rename => _rename(context),
          _ChatAction.delete => _delete(context),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _ChatAction.rename,
            child: ListTile(
              leading: Icon(Icons.drive_file_rename_outline),
              title: Text('Rename'),
            ),
          ),
          PopupMenuItem(
            value: _ChatAction.delete,
            child: ListTile(
              leading: Icon(Icons.delete_outline, color: AppColors.danger),
              title: Text('Delete', style: TextStyle(color: AppColors.danger)),
            ),
          ),
        ],
      ),
    );
  }
}
