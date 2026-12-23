import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gpt_markdown/gpt_markdown.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../data/models/chat_message.dart';

/// One message in the chat.
///
/// User messages sit in a grey bubble on the right; assistant answers run
/// full width as rendered Markdown, the way most AI chat apps read best on
/// a phone. Long-press either to copy it.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.text,
    this.showActions = true,
  });

  final ChatMessage message;

  /// What to render, which differs from [message] while an answer is
  /// still being revealed.
  final String text;

  /// Hidden while the answer is still appearing.
  final bool showActions;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: message.content));
    if (context.mounted) showAppSnackBar(context, 'Copied to clipboard');
  }

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.sizeOf(context).width;

    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          onLongPress: () => _copy(context),
          child: Container(
            constraints: BoxConstraints(maxWidth: maxWidth * 0.78),
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.userBubble,
              borderRadius: BorderRadius.circular(
                18,
              ).copyWith(bottomRight: const Radius.circular(6)),
            ),
            child: SelectableText(
              text,
              style: const TextStyle(fontSize: 16, height: 1.4),
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: () => _copy(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GptMarkdown(
              text,
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
            if (showActions)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: IconButton(
                  tooltip: 'Copy answer',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () => _copy(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pulsing dot shown while waiting for the first word of an answer.
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ThinkBOT is thinking',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.75, end: 1.15).animate(
              CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
            ),
            child: Container(
              width: 16,
              height: 16,
              decoration: const BoxDecoration(
                color: AppColors.textPrimary,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
