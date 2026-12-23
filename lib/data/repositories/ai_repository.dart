import '../models/chat_message.dart';

/// Talks to the language model. Implementations never hold an API key;
/// they call a backend that does.
abstract interface class AiRepository {
  /// Whether this build can reach a model at all. When `false`, [reply]
  /// throws an `AppFailure` explaining what still needs setting up.
  bool get isAvailable;

  /// Returns the assistant's reply to the last user message in [history].
  Future<String> reply(List<ChatMessage> history);

  /// Suggests a two-to-four word title for a chat that starts with
  /// [firstMessage]. Returns `null` when no usable title came back.
  Future<String?> suggestTitle(String firstMessage);
}
