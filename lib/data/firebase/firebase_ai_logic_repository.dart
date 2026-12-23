import 'package:firebase_ai/firebase_ai.dart';

import '../../core/errors/app_failure.dart';
import '../ai/chat_history.dart';
import '../ai/system_prompt.dart';
import '../models/chat_message.dart';
import '../repositories/ai_repository.dart';

/// Reaches Gemini through Firebase AI Logic (Gemini Developer API).
///
/// Firebase stores the Gemini key server-side and proxies each request, so
/// the app still ships without a key. Works on the free Spark plan. Protect
/// it with App Check before a public release, because this path has no
/// per-user limit of its own.
class FirebaseAiLogicRepository implements AiRepository {
  FirebaseAiLogicRepository({
    this.modelName = 'gemini-2.5-flash',
    FirebaseAI? ai,
  }) : _ai = ai ?? FirebaseAI.googleAI();

  final String modelName;
  final FirebaseAI _ai;

  late final GenerativeModel _chatModel = _ai.generativeModel(
    model: modelName,
    systemInstruction: Content.system(SystemPrompts.assistant),
    generationConfig: GenerationConfig(temperature: 0.9, maxOutputTokens: 4096),
  );

  late final GenerativeModel _titleModel = _ai.generativeModel(
    model: modelName,
    systemInstruction: Content.system(SystemPrompts.title),
    generationConfig: GenerationConfig(temperature: 0.4, maxOutputTokens: 256),
  );

  @override
  bool get isAvailable => true;

  @override
  Future<String> reply(List<ChatMessage> history) async {
    final contents = [
      for (final message in ChatHistory.trimForRequest(history))
        message.isUser
            ? Content.text(message.content)
            : Content.model([TextPart(message.content)]),
    ];
    final text = await _generate(_chatModel, contents);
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
      final text = await _generate(_titleModel, [Content.text(firstMessage)]);
      return ChatHistory.cleanTitle(text);
    } on AppFailure {
      return null; // A missing title is cosmetic; keep the default.
    }
  }

  Future<String?> _generate(
    GenerativeModel model,
    List<Content> contents,
  ) async {
    try {
      final response = await model.generateContent(contents);
      return response.text;
    } on FirebaseAIException catch (error) {
      throw mapError(error);
    }
  }

  /// Turns an AI Logic failure into a message the user can act on.
  ///
  /// Public and static so the mapping can be unit-tested without a network.
  static AppFailure mapError(FirebaseAIException error) {
    // App Check rejections arrive as generic server errors, so match on the
    // message. They mean this build couldn't prove it is the genuine app,
    // which is a release/setup problem rather than something to retry.
    if (error.message.toLowerCase().contains('app check')) {
      return const AppFailure(
        'This build of ThinkBOT could not be verified by Firebase App Check, '
        'so AI replies are blocked. Install the latest release, or see '
        'SETUP.md if you built the app yourself.',
        code: 'app-check',
      );
    }
    return switch (error) {
      QuotaExceeded() => const AppFailure(
        'The AI has reached its usage limit for now. Please try again later.',
        code: 'quota',
      ),
      ServiceApiNotEnabled() => const AppFailure(
        'Firebase AI Logic is not enabled for this project yet. See SETUP.md.',
        code: 'api-disabled',
      ),
      UnsupportedUserLocation() => const AppFailure(
        'The AI service is not available in your region yet.',
        code: 'location',
      ),
      _ => AppFailure(AppFailure.unknown.message, code: error.message),
    };
  }
}
