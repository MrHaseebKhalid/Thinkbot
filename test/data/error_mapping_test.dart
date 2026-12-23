import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:think_bot/data/firebase/cloud_function_ai_repository.dart';
import 'package:think_bot/data/firebase/firebase_ai_logic_repository.dart';
import 'package:think_bot/data/firebase/firebase_auth_repository.dart';

void main() {
  test('sign-in errors never reveal whether an email is registered', () {
    final messages = [
      'user-not-found',
      'wrong-password',
      'invalid-credential',
    ].map((code) => FirebaseAuthRepository.mapError(code).message).toSet();
    expect(messages, hasLength(1));
  });

  test('unknown auth codes fall back to a generic message', () {
    final failure = FirebaseAuthRepository.mapError('something-new');
    expect(failure.code, 'something-new');
    expect(failure.message, contains('try again'));
  });

  test('callable errors map to actionable messages', () {
    expect(
      CloudFunctionAiRepository.mapError(
        'resource-exhausted',
        'Limit hit',
      ).message,
      'Limit hit',
    );
    expect(
      CloudFunctionAiRepository.mapError('not-found').message,
      contains('SETUP.md'),
    );
    expect(
      CloudFunctionAiRepository.mapError('unauthenticated').code,
      'unauthenticated',
    );
  });

  test('AI Logic errors map to actionable messages', () {
    // App Check rejections are generic server errors; the message decides.
    expect(
      FirebaseAiLogicRepository.mapError(
        ServerException('Firebase App Check token is invalid.'),
      ).code,
      'app-check',
    );
    expect(
      FirebaseAiLogicRepository.mapError(QuotaExceeded('quota')).code,
      'quota',
    );
    expect(
      FirebaseAiLogicRepository.mapError(UnsupportedUserLocation()).code,
      'location',
    );
    expect(
      FirebaseAiLogicRepository.mapError(ServerException('boom')).message,
      contains('try again'),
    );
  });
}
