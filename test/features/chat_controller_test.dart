import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:think_bot/core/errors/app_failure.dart';
import 'package:think_bot/data/local/local_chat_repository.dart';
import 'package:think_bot/features/chat/chat_controller.dart';

import '../support/fakes.dart';

void main() {
  late Directory dir;
  late LocalChatRepository chats;
  late FakeAiRepository ai;
  late ChatController controller;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('thinkbot_ctrl_');
    Hive.init(dir.path);
    chats = LocalChatRepository(await Hive.openBox<dynamic>('chats'));
    ai = FakeAiRepository();
    controller = ChatController(
      chats: chats,
      ai: ai,
      revealInterval: Duration.zero,
    )..attachUser('u1');
  });

  tearDown(() async {
    controller.dispose();
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test('first message creates, saves and names a conversation', () async {
    ai.willReply('Hello Haseeb!');
    await controller.send('  Hi there  ');
    await settle();

    expect(controller.messages.map((m) => m.content), [
      'Hi there',
      'Hello Haseeb!',
    ]);
    expect(controller.conversations, hasLength(1));
    expect(controller.conversations.single.title, 'Test Title');

    final stored = await chats.loadMessages(
      'u1',
      controller.activeConversationId!,
    );
    expect(stored, hasLength(2));
  });

  test('sends the whole conversation as context', () async {
    await controller.send('one');
    await controller.send('two');
    expect(ai.requests.last.map((m) => m.content), ['one', 'OK', 'two']);
  });

  test('a failure keeps the question and can be retried', () async {
    ai.willFail(const AppFailure('busy', code: 'unavailable'));
    await controller.send('Question');
    expect(controller.error?.code, 'unavailable');
    expect(controller.messages.single.content, 'Question');

    ai.willReply('Answer');
    await controller.retry();
    expect(controller.error, isNull);
    expect(controller.messages.last.content, 'Answer');
  });

  test('ignores empty input and input while busy', () async {
    await controller.send('   ');
    expect(controller.messages, isEmpty);

    ai.gate = Completer<void>();
    final first = controller.send('first');
    await controller.send('second');
    ai.gate!.complete();
    await first;
    expect(controller.messages.map((m) => m.content), ['first', 'OK']);
  });

  test('a late reply does not leak into a newly opened chat', () async {
    ai.gate = Completer<void>();
    final pending = controller.send('slow question');
    await settle();
    controller.startNewChat();
    ai.gate!.complete();
    await pending;

    expect(controller.messages, isEmpty);
    // It was still saved to the original conversation.
    final original = controller.conversations.single.id;
    expect(await chats.loadMessages('u1', original), hasLength(2));
  });

  test('opening a conversation loads its messages', () async {
    await controller.send('remember me');
    final id = controller.activeConversationId!;
    controller.startNewChat();
    expect(controller.messages, isEmpty);

    await controller.openConversation(id);
    expect(controller.messages.first.content, 'remember me');
  });

  test('deleting the open conversation resets the screen', () async {
    await controller.send('to delete');
    await controller.deleteConversation(controller.activeConversationId!);
    await settle();
    expect(controller.activeConversationId, isNull);
    expect(controller.conversations, isEmpty);
  });

  test('signing out clears all state', () async {
    await controller.send('private');
    controller.attachUser(null);
    expect(controller.messages, isEmpty);
    expect(controller.conversations, isEmpty);
  });

  test('reveals a new answer progressively, then in full', () async {
    final revealing = ChatController(
      chats: chats,
      ai: ai,
      revealInterval: const Duration(milliseconds: 1),
    )..attachUser('u1');
    ai.willReply(List.filled(30, 'word').join(' '));
    await revealing.send('long please');

    final answer = revealing.messages.last;
    expect(revealing.isRevealing, isTrue);
    expect(
      revealing.displayTextFor(answer).length,
      lessThan(answer.content.length),
    );

    revealing.skipReveal();
    expect(revealing.isRevealing, isFalse);
    expect(revealing.displayTextFor(answer), answer.content);
    revealing.dispose();
  });
}
