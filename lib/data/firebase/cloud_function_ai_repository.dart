import 'package:cloud_functions/cloud_functions.dart';

import '../../core/errors/app_failure.dart';
import '../ai/chat_history.dart';
import '../models/chat_message.dart';
import '../repositories/ai_repository.dart';

/// Reaches Gemini through the `chat` Cloud Function in `functions/`.
///
/// The function holds the API key in Secret Manager, checks the caller's
/// Firebase ID token (attached automatically by the SDK), validates the
/// request and applies a per-user daily limit.
class CloudFunctionAiRepository implements AiRepository {
  CloudFunctionAiRepository({FirebaseFunctions? functions, String? region})
    : _functions = functions ?? FirebaseFunctions.instanceFor(region: region);

  final FirebaseFunctions _functions;

  HttpsCallable get _chat => _functions.httpsCallable(
    'chat',
    options: HttpsCallableOptions(timeout: const Duration(seconds: 70)),
  );

  @override
  bool get isAvailable => true;

  @override
  Future<String> reply(List<ChatMessage> history) async {
    final messages = ChatHistory.trimForRequest(history);
    final text = await _call('reply', messages);
    if (text == null || text.trim().isEmpty) {
      throw const AppFailure(
        'The AI returned an empty answer. Please try again.',
        code: 'empty',
      );
    }
    return text.trim();
  }

  @override
  Future<String?> suggestTitle(String firstMessage) async {
    try {
      final text = await _call('title', [ChatMessage.user(firstMessage)]);
      return ChatHistory.cleanTitle(text);
    } on AppFailure {
      return null; // A missing title is cosmetic; keep the default.
    }
  }

  Future<String?> _call(String mode, List<ChatMessage> messages) async {
    try {
      final result = await _chat.call<Map<String, dynamic>>({
        'mode': mode,
        'messages': [
          for (final message in messages)
            {'role': message.role.name, 'content': message.content},
        ],
      });
      return result.data['text'] as String?;
    } on FirebaseFunctionsException catch (error) {
      throw mapError(error.code, error.message);
    }
  }

  /// Converts callable error codes into user-facing failures.
  static AppFailure mapError(String code, [String? serverMessage]) {
    switch (code) {
      case 'unauthenticated':
        return const AppFailure(
          'Please sign in again to keep chatting.',
          code: 'unauthenticated',
        );
      case 'resource-exhausted':
        return AppFailure(
          serverMessage ?? 'Daily message limit reached. Try again tomorrow.',
          code: code,
        );
      case 'unavailable':
      case 'deadline-exceeded':
        return AppFailure(
          'The AI is busy right now. Please try again in a moment.',
          code: code,
        );
      case 'not-found':
        return const AppFailure(
          'The chat backend is not deployed yet. See SETUP.md.',
          code: 'not-found',
        );
      case 'invalid-argument':
        return const AppFailure(
          'This chat is too long. Please start a new chat.',
          code: 'invalid-argument',
        );
      default:
        return AppFailure(AppFailure.unknown.message, code: code);
    }
  }
}
