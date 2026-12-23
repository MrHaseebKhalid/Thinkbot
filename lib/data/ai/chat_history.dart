import '../models/chat_message.dart';

/// Shapes what gets sent to the model.
abstract final class ChatHistory {
  /// Matches the server limits in `functions/src/validation.ts`.
  static const int maxMessages = 40;
  static const int maxTotalChars = 48000;

  /// Keeps the most recent turns that fit the limits, oldest first.
  ///
  /// Long chats would otherwise grow every request until the backend
  /// rejects it; dropping the oldest turns keeps the conversation going
  /// with the context that matters most.
  static List<ChatMessage> trimForRequest(List<ChatMessage> history) {
    final kept = <ChatMessage>[];
    var chars = 0;
    for (final message in history.reversed) {
      if (message.content.trim().isEmpty) continue;
      if (kept.length == maxMessages) break;
      if (chars + message.content.length > maxTotalChars && kept.isNotEmpty) {
        break;
      }
      kept.add(message);
      chars += message.content.length;
    }
    final ordered = kept.reversed.toList();
    // Gemini expects the conversation to open with a user turn.
    while (ordered.isNotEmpty && !ordered.first.isUser) {
      ordered.removeAt(0);
    }
    return ordered;
  }

  /// Cleans a model-suggested title: strips quotes, punctuation and extra
  /// words. Returns `null` if nothing usable is left.
  static String? cleanTitle(String? raw) {
    if (raw == null) return null;
    final firstLine = raw.trim().split('\n').first;
    final words = firstLine
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(5)
        .toList();
    if (words.isEmpty) return null;
    final title = words.join(' ');
    return title.length > 60 ? title.substring(0, 60).trimRight() : title;
  }
}
