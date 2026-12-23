import 'dart:async';

import 'package:think_bot/core/errors/app_failure.dart';
import 'package:think_bot/data/models/chat_message.dart';
import 'package:think_bot/data/repositories/ai_repository.dart';

/// Scriptable AI backend for tests: queue replies or failures in order.
class FakeAiRepository implements AiRepository {
  FakeAiRepository({this.isAvailable = true, this.title = 'Test Title'});

  @override
  final bool isAvailable;
  final String? title;

  final List<Object> _queue = [];
  final List<List<ChatMessage>> requests = [];
  Completer<void>? gate;

  void willReply(String text) => _queue.add(text);
  void willFail(AppFailure failure) => _queue.add(failure);

  @override
  Future<String> reply(List<ChatMessage> history) async {
    requests.add(List.of(history));
    if (gate != null) await gate!.future;
    final next = _queue.isEmpty ? 'OK' : _queue.removeAt(0);
    if (next is AppFailure) throw next;
    return next as String;
  }

  @override
  Future<String?> suggestTitle(String firstMessage) async => title;
}
