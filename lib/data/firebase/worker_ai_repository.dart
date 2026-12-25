import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../core/errors/app_failure.dart';
import '../ai/chat_history.dart';
import '../models/chat_message.dart';
import '../repositories/ai_repository.dart';

/// Returns the signed-in user's Firebase ID token, or `null` when signed out.
typedef IdTokenProvider = Future<String?> Function({bool forceRefresh});

/// Reaches Gemini through ThinkBOT's free AI gateway: the Cloudflare Worker
/// in `worker/`.
///
/// The Worker holds the Gemini key as a secret, accepts only verified
/// Firebase users (the ID token travels in the `Authorization` header) and
/// applies per-user limits. Unlike Firebase AI Logic it doesn't need App
/// Check, so it works for APKs installed from GitHub; unlike the Cloud
/// Function it runs on a free plan.
class WorkerAiRepository implements AiRepository {
  WorkerAiRepository({
    required Uri endpoint,
    http.Client? client,
    IdTokenProvider? idToken,
    this.timeout = const Duration(seconds: 70),
  }) : _chatUri = endpoint.resolve('/chat'),
       _client = client ?? http.Client(),
       _idToken = idToken ?? _firebaseIdToken;

  final Uri _chatUri;
  final http.Client _client;
  final IdTokenProvider _idToken;

  /// How long to wait for a reply before giving up.
  final Duration timeout;

  static Future<String?> _firebaseIdToken({bool forceRefresh = false}) =>
      FirebaseAuth.instance.currentUser?.getIdToken(forceRefresh) ??
      Future.value();

  @override
  bool get isAvailable => true;

  @override
  Future<String> reply(List<ChatMessage> history) async {
    final text = await _call('reply', ChatHistory.trimForRequest(history));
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
    final body = jsonEncode({
      'mode': mode,
      'messages': [
        for (final message in messages)
          {'role': message.role.name, 'content': message.content},
      ],
    });

    var response = await _post(body, forceRefresh: false);
    // A token can expire between two messages; refresh it once and retry
    // before telling the user to sign in again.
    if (response.statusCode == 401) {
      response = await _post(body, forceRefresh: true);
    }

    final decoded = _decode(response.body);
    if (response.statusCode == 200) {
      return decoded?['text'] as String?;
    }
    final error = decoded?['error'] as Map<String, dynamic>?;
    throw mapError(
      response.statusCode,
      error?['code'] as String?,
      error?['message'] as String?,
    );
  }

  Future<http.Response> _post(String body, {required bool forceRefresh}) async {
    final token = await _idToken(forceRefresh: forceRefresh);
    if (token == null) throw mapError(401, 'unauthenticated', null);
    try {
      return await _client
          .post(
            _chatUri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: body,
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const AppFailure(
        'The AI is taking too long. Please try again.',
        code: 'timeout',
      );
    } on http.ClientException {
      throw AppFailure.network;
    }
  }

  static Map<String, dynamic>? _decode(String body) {
    try {
      final value = jsonDecode(body);
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }

  /// Converts the Worker's `{error: {code, message}}` into a user-facing
  /// failure. Public and static so it is unit-tested without a network.
  static AppFailure mapError(int status, String? code, String? message) {
    switch (code) {
      case 'unauthenticated':
        return const AppFailure(
          'Please sign in again to keep chatting.',
          code: 'unauthenticated',
        );
      case 'unverified':
        return const AppFailure(
          'Please verify your email address to start chatting.',
          code: 'unverified',
        );
      case 'rate-limited':
      case 'daily-limit':
        // The Worker's message says which limit and when to retry.
        return AppFailure(
          message ?? 'You have reached the message limit for now.',
          code: code,
        );
      case 'not-configured':
        return const AppFailure(
          'AI replies are not switched on for this server yet. See SETUP.md.',
          code: 'not-configured',
        );
      case 'invalid-argument':
      case 'too-large':
        return const AppFailure(
          'This chat is too long. Please start a new chat.',
          code: 'invalid-argument',
        );
      case 'unavailable':
        return const AppFailure(
          'The AI is busy right now. Please try again in a moment.',
          code: 'unavailable',
        );
    }
    // Unknown codes, or a proxy's HTML error page: fall back on the status.
    if (status >= 500) {
      return const AppFailure(
        'The AI is busy right now. Please try again in a moment.',
        code: 'unavailable',
      );
    }
    return AppFailure(AppFailure.unknown.message, code: code ?? 'http-$status');
  }
}
