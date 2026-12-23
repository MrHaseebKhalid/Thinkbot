import 'dart:convert';

import 'package:http/http.dart' as http;

class ChatAPI {
  /// API keys must never live in client code: anything shipped in an APK or
  /// pushed to a public repository can be extracted and abused. The key was
  /// removed from here; AI requests will go through a Firebase backend that
  /// keeps the key server-side. Until that backend is wired in, this stays
  /// empty and [fetchAIResponse] returns an error instead of calling Gemini.
  static const String _geminiApiKey = '';

  /// Primary model (Google AI Studio free tier). gemini-2.0-flash often has 0 quota now.
  static const String _geminiModel = 'gemini-2.5-flash';

  /// Tried in order if the primary model fails (429 quota, 404, 503).
  static const List<String> _geminiFallbackModels = [
    'gemini-2.5-flash-lite',
    'gemini-2.0-flash-lite',
  ];

  Future<String> fetchAIResponse(
    List chatMap, {
    required double temperature,
    required double maxTokens,
    required int frequencyPenalty,
  }) async {
    if (_geminiApiKey.isEmpty || _geminiApiKey == 'YOUR_GEMINI_API_KEY_HERE') {
      return 'Error';
    }

    final headers = {'Content-Type': 'application/json'};

    final payload = _buildGeminiPayload(
      chatMap,
      temperature: temperature,
      maxTokens: maxTokens,
      frequencyPenalty: frequencyPenalty,
    );

    final modelsToTry = [_geminiModel, ..._geminiFallbackModels];

    try {
      for (final model in modelsToTry) {
        final url =
            'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_geminiApiKey';

        final response = await http
            .post(Uri.parse(url), headers: headers, body: jsonEncode(payload))
            .timeout(const Duration(seconds: 40));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final reply = _extractGeminiText(data);
          if (reply != null && reply.isNotEmpty) {
            return reply;
          }
          continue;
        }

        // Retry with next model on quota / unavailable / not found.
        if (_shouldTryNextModel(response.statusCode, response.body)) {
          continue;
        }

        return 'Error';
      }

      return 'Error';
    } catch (e) {
      return 'Error : ${e.runtimeType}';
    }
  }

  bool _shouldTryNextModel(int statusCode, String body) {
    if (statusCode == 404 || statusCode == 503) return true;
    if (statusCode != 429) return false;
    final lower = body.toLowerCase();
    return lower.contains('quota') ||
        lower.contains('resource_exhausted') ||
        lower.contains('rate');
  }

  Map<String, dynamic> _buildGeminiPayload(
    List chatMap, {
    required double temperature,
    required double maxTokens,
    required int frequencyPenalty,
  }) {
    final contents = <Map<String, dynamic>>[];
    String? systemText;

    for (final raw in chatMap) {
      if (raw is! Map) continue;
      final role = raw['role']?.toString();
      final content = raw['content']?.toString() ?? '';

      if (role == 'system') {
        systemText = systemText == null ? content : '$systemText\n\n$content';
        continue;
      }

      if (role != 'user' && role != 'assistant') continue;

      contents.add({
        'role': role == 'assistant' ? 'model' : 'user',
        'parts': [
          {'text': content},
        ],
      });
    }

    // Gemini 2.5 uses "thinking" tokens; very low limits return empty text.
    final outputTokens = maxTokens.round().clamp(64, 8192);

    final generationConfig = <String, dynamic>{
      'temperature': temperature,
      'maxOutputTokens': outputTokens,
    };

    final payload = <String, dynamic>{
      'contents': contents,
      'generationConfig': generationConfig,
    };

    if (systemText != null && systemText.isNotEmpty) {
      payload['systemInstruction'] = {
        'parts': [
          {'text': systemText},
        ],
      };
    }

    return payload;
  }

  String? _extractGeminiText(Map<String, dynamic> data) {
    final candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;

    final candidate = candidates[0];
    if (candidate is! Map) return null;

    final finishReason = candidate['finishReason']?.toString();
    if (finishReason == 'SAFETY' || finishReason == 'RECITATION') {
      return null;
    }

    final content = candidate['content'];
    if (content is! Map) return null;

    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) return null;

    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is! Map) continue;
      final text = part['text'];
      if (text is String && text.isNotEmpty) {
        buffer.write(text);
      }
    }

    final reply = buffer.toString().trim();
    return reply.isEmpty ? null : reply;
  }
}

// PREVIOUS MODEL INFO:

// const url = "https://api.deepinfra.com/v1/openai/chat/completions";
// "model": "meta-llama/Meta-Llama-3-8B-Instruct"

// const url = "https://openrouter.ai/api/v1/chat/completions";
// "model": "deepseek/deepseek-r1:free",

// Good and free models :

// const url = "https://openrouter.ai/api/v1/chat/completions";
// "model": "meta-llama/llama-3.3-70b-instruct:free",
// "model": "mistralai/mistral-7b-instruct:free",
// "model": "deepseek/deepseek-chat-v3.1:free",
