import '../../core/errors/app_failure.dart';
import '../models/chat_message.dart';
import '../repositories/ai_repository.dart';

/// Stand-in used when no AI backend is configured for this build.
///
/// The app still opens, signs in and keeps chats; sending a message explains
/// what is missing instead of failing silently. There is deliberately no
/// "paste your key here" fallback: client-side keys are how the original key
/// leaked.
class UnavailableAiRepository implements AiRepository {
  const UnavailableAiRepository();

  static const AppFailure failure = AppFailure(
    'AI replies are not connected in this build yet. Connect Firebase and '
    'deploy the chat backend (see SETUP.md) to start chatting.',
    code: 'ai-unavailable',
  );

  @override
  bool get isAvailable => false;

  @override
  Future<String> reply(List<ChatMessage> history) async => throw failure;

  @override
  Future<String?> suggestTitle(String firstMessage) async => null;
}
