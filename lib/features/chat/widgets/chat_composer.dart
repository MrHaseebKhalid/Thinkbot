import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Message input with a send button.
///
/// While a reply is on its way the button turns into a stop button that
/// shows the rest of the answer at once ([onStop]).
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.onSend,
    required this.isBusy,
    this.onStop,
    this.focusNode,
  });

  final ValueChanged<String> onSend;
  final bool isBusy;
  final VoidCallback? onStop;
  final FocusNode? focusNode;

  /// Matches the server's per-message limit.
  static const int maxLength = 8000;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _controller = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final hasText = _controller.text.trim().isNotEmpty;
      if (hasText != _hasText) setState(() => _hasText = hasText);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.isBusy) return;
    widget.onSend(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _hasText && !widget.isBusy;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.borderStrong),
          ),
          padding: const EdgeInsets.only(left: 16, right: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: widget.focusNode,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: ChatComposer.maxLength,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 16),
                  decoration: const InputDecoration(
                    hintText: 'Ask anything…',
                    // The field sits inside the rounded container, so it
                    // draws no border or fill of its own.
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: widget.isBusy
                    ? IconButton.filled(
                        tooltip: 'Show full answer',
                        onPressed: widget.onStop,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.surfaceHigh,
                        ),
                        icon: const Icon(Icons.stop_rounded, size: 20),
                      )
                    : IconButton.filled(
                        tooltip: 'Send',
                        onPressed: canSend ? _send : null,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.ember,
                          foregroundColor: AppColors.background,
                          disabledBackgroundColor: AppColors.surfaceHigh,
                          disabledForegroundColor: AppColors.textMuted,
                        ),
                        icon: const Icon(Icons.arrow_upward_rounded, size: 22),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
