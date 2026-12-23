import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:think_bot/data/local/local_chat_repository.dart';
import 'package:think_bot/data/models/chat_message.dart';
import 'package:think_bot/data/models/conversation.dart';

void main() {
  late Directory dir;
  late LocalChatRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('thinkbot_chat_');
    Hive.init(dir.path);
    repo = LocalChatRepository(await Hive.openBox<dynamic>('chats'));
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test('stores messages in order and bumps updatedAt', () async {
    final chat = await repo.createConversation('u1');
    expect(chat.title, Conversation.defaultTitle);

    final later = DateTime.now().add(const Duration(minutes: 1));
    await repo.addMessage('u1', chat.id, ChatMessage.user('Hi'));
    await repo.addMessage(
      'u1',
      chat.id,
      ChatMessage.assistant('Hello!', at: later),
    );

    final messages = await repo.loadMessages('u1', chat.id);
    expect(messages.map((m) => m.content), ['Hi', 'Hello!']);
    expect(messages.first.role, MessageRole.user);

    final listed = (await repo.watchConversations('u1').first).single;
    expect(
      listed.updatedAt.millisecondsSinceEpoch,
      later.millisecondsSinceEpoch,
    );
  });

  test('keeps each user\'s conversations separate', () async {
    await repo.createConversation('u1');
    await repo.createConversation('u2');
    expect(await repo.watchConversations('u1').first, hasLength(1));
    expect(await repo.watchConversations('u2').first, hasLength(1));

    await repo.deleteAll('u1');
    expect(await repo.watchConversations('u1').first, isEmpty);
    expect(await repo.watchConversations('u2').first, hasLength(1));
  });

  test('lists the most recently active chat first', () async {
    final older = await repo.createConversation('u1', title: 'Older');
    await repo.createConversation('u1', title: 'Newer');
    await repo.addMessage(
      'u1',
      older.id,
      ChatMessage.user(
        'bump',
        at: DateTime.now().add(const Duration(hours: 1)),
      ),
    );
    final titles = (await repo.watchConversations('u1').first)
        .map((c) => c.title)
        .toList();
    expect(titles, ['Older', 'Newer']);
  });

  test('renames and deletes a conversation', () async {
    final chat = await repo.createConversation('u1');
    await repo.renameConversation('u1', chat.id, '  Trip plan ');
    expect(
      (await repo.watchConversations('u1').first).single.title,
      'Trip plan',
    );

    await repo.deleteConversation('u1', chat.id);
    expect(await repo.watchConversations('u1').first, isEmpty);
    expect(await repo.loadMessages('u1', chat.id), isEmpty);
  });

  test('watch emits when this user\'s chats change', () async {
    final stream = repo.watchConversations('u1');
    final expectation = expectLater(
      stream.map((list) => list.length),
      emitsInOrder([0, 1]),
    );
    await repo.createConversation('u1');
    await expectation;
  });
}
