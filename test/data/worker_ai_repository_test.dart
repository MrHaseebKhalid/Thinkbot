import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:think_bot/core/errors/app_failure.dart';
import 'package:think_bot/data/firebase/worker_ai_repository.dart';
import 'package:think_bot/data/models/chat_message.dart';

void main() {
  final endpoint = Uri.parse('https://ai.example.com');

  WorkerAiRepository repo(
    MockClientHandler handler, {
    List<bool>? refreshes,
    String? token = 'id-token',
  }) {
    return WorkerAiRepository(
      endpoint: endpoint,
      client: MockClient(handler),
      idToken: ({bool forceRefresh = false}) async {
        refreshes?.add(forceRefresh);
        return token == null ? null : '$token${forceRefresh ? '-fresh' : ''}';
      },
    );
  }

  http.Response jsonResponse(int status, Object body) =>
      http.Response(jsonEncode(body), status);

  test(
    'sends the conversation with the ID token and returns the reply',
    () async {
      late http.Request sent;
      final reply = await repo((request) async {
        sent = request;
        return jsonResponse(200, {'text': '  Hello!  '});
      }).reply([ChatMessage.user('Hi')]);

      expect(reply, 'Hello!');
      expect(sent.url.toString(), 'https://ai.example.com/chat');
      expect(sent.headers['Authorization'], 'Bearer id-token');
      expect(jsonDecode(sent.body), {
        'mode': 'reply',
        'messages': [
          {'role': 'user', 'content': 'Hi'},
        ],
      });
    },
  );

  test('refreshes an expired token once, then retries', () async {
    final refreshes = <bool>[];
    var calls = 0;
    final reply = await repo((request) async {
      calls++;
      return request.headers['Authorization'] == 'Bearer id-token-fresh'
          ? jsonResponse(200, {'text': 'ok'})
          : jsonResponse(401, {
              'error': {'code': 'unauthenticated', 'message': 'expired'},
            });
    }, refreshes: refreshes).reply([ChatMessage.user('Hi')]);

    expect(reply, 'ok');
    expect(calls, 2);
    expect(refreshes, [false, true]);
  });

  test('a signed-out user gets a sign-in message without a request', () async {
    var calls = 0;
    final future = repo((request) async {
      calls++;
      return jsonResponse(200, {'text': 'x'});
    }, token: null).reply([ChatMessage.user('Hi')]);

    await expectLater(
      future,
      throwsA(
        isA<AppFailure>().having((f) => f.code, 'code', 'unauthenticated'),
      ),
    );
    expect(calls, 0);
  });

  test('surfaces server errors as actionable failures', () async {
    final future = repo(
      (request) async => jsonResponse(429, {
        'error': {
          'code': 'daily-limit',
          'message': 'Daily message limit reached. Please try again tomorrow.',
        },
      }),
    ).reply([ChatMessage.user('Hi')]);

    await expectLater(
      future,
      throwsA(
        isA<AppFailure>()
            .having((f) => f.code, 'code', 'daily-limit')
            .having((f) => f.message, 'message', contains('tomorrow')),
      ),
    );
  });

  test('network failures map to the offline message', () async {
    final future = repo(
      (request) async => throw http.ClientException('no route'),
    ).reply([ChatMessage.user('Hi')]);
    await expectLater(future, throwsA(AppFailure.network));
  });

  test('a failed title request falls back to the default title', () async {
    final title = await repo(
      (request) async => http.Response('<html>Bad gateway</html>', 502),
    ).suggestTitle('Plan a trip to Hunza');
    expect(title, isNull);
  });

  test('mapError covers every code the Worker sends', () {
    expect(
      WorkerAiRepository.mapError(403, 'unverified', null).code,
      'unverified',
    );
    expect(
      WorkerAiRepository.mapError(503, 'not-configured', null).message,
      contains('SETUP.md'),
    );
    expect(
      WorkerAiRepository.mapError(413, 'too-large', null).code,
      'invalid-argument',
    );
    expect(WorkerAiRepository.mapError(502, null, null).code, 'unavailable');
    expect(WorkerAiRepository.mapError(418, null, null).code, 'http-418');
  });
}
