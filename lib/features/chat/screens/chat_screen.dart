import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/auth_controller.dart';
import '../chat_controller.dart';
import '../widgets/chat_composer.dart';
import '../widgets/history_drawer.dart';
import '../widgets/message_bubble.dart';

/// The main screen: one conversation, the composer and the history drawer.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _scroll = ScrollController();
  final _composerFocus = FocusNode();
  int _lastCount = 0;
  bool _stickToBottom = true;

  @override
  void initState() {
    super.initState();
    // Stop auto-scrolling once the user scrolls up to read; resume when
    // they come back to the bottom.
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final distance = _scroll.position.maxScrollExtent - _scroll.offset;
      _stickToBottom = distance < 80;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool force = false}) {
    if (!force && !_stickToBottom) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _send(String text) {
    _stickToBottom = true;
    context.read<ChatController>().send(text);
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatController>();

    // Follow new messages and the growing answer.
    final count = chat.messages.length;
    if (count != _lastCount || chat.isRevealing || chat.isSending) {
      _scrollToBottom(force: count > _lastCount);
      _lastCount = count;
    }

    return Scaffold(
      drawer: const HistoryDrawer(),
      onDrawerChanged: (_) => _composerFocus.unfocus(),
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Chats',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: const Text('ThinkBOT'),
        actions: [
          IconButton(
            tooltip: 'New chat',
            icon: const Icon(Icons.edit_square),
            onPressed: chat.hasMessages ? chat.startNewChat : null,
          ),
          const SizedBox(width: 4),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(),
        ),
      ),
      body: GestureDetector(
        onTap: _composerFocus.unfocus,
        behavior: HitTestBehavior.translucent,
        child: Column(
          children: [
            if (!chat.isAiAvailable) const _SetupBanner(),
            Expanded(
              child: chat.isLoadingMessages
                  ? const Center(child: CircularProgressIndicator())
                  : chat.hasMessages
                  ? _MessageList(controller: _scroll)
                  : _EmptyState(onSuggestion: _send),
            ),
            if (chat.error != null)
              _ErrorBar(message: chat.error!.message, onRetry: chat.retry),
            ChatComposer(
              focusNode: _composerFocus,
              isBusy: chat.isBusy,
              onSend: _send,
              onStop: chat.skipReveal,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatController>();
    final messages = chat.messages;
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      // One extra row for the typing indicator while waiting.
      itemCount: messages.length + (chat.isSending ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == messages.length) return const TypingIndicator();
        final message = messages[index];
        final isRevealing = chat.isRevealing && index == messages.length - 1;
        return MessageBubble(
          key: ValueKey(message.id),
          message: message,
          text: chat.displayTextFor(message),
          showActions: !isRevealing,
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onSuggestion});

  final ValueChanged<String> onSuggestion;

  static const List<String> _suggestions = [
    'Explain a concept simply',
    'Help me plan my day',
    'Review my code',
    'Write a short email',
  ];

  @override
  Widget build(BuildContext context) {
    final name = context.select<AuthController, String>(
      (auth) => auth.user?.firstName ?? '',
    );
    final aiReady = context.select<ChatController, bool>(
      (chat) => chat.isAiAvailable,
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name.isEmpty ? 'Hi there,' : 'Hi $name,',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 8),
            const Text(
              'What do you want to ask?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24),
            ),
            if (aiReady) ...[
              const SizedBox(height: 32),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final suggestion in _suggestions)
                    ActionChip(
                      label: Text(suggestion),
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.border),
                      onPressed: () => onSuggestion(suggestion),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  const _ErrorBar({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 14))),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Tells the user why answers can't come yet, instead of failing later.
class _SetupBanner extends StatelessWidget {
  const _SetupBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.ember.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: const Text(
        'Offline mode: chats are saved on this phone, and AI replies turn on '
        'once the app is connected to its Firebase backend.',
        style: TextStyle(fontSize: 13, height: 1.4),
      ),
    );
  }
}
