import 'package:flutter_test/flutter_test.dart';
import 'package:think_bot/data/models/app_user.dart';
import 'package:think_bot/data/models/chat_message.dart';
import 'package:think_bot/data/models/conversation.dart';

void main() {
  test('ChatMessage survives a JSON round trip', () {
    final message = ChatMessage.user(
      'Explain Hive',
      at: DateTime(2026, 12, 23),
    );
    expect(ChatMessage.fromJson(message.toJson()), message);
  });

  test('ChatMessage tolerates an unknown role', () {
    final message = ChatMessage.fromJson({
      'id': 'x',
      'role': 'system',
      'content': 'hi',
      'createdAt': 0,
    });
    expect(message.role, MessageRole.assistant);
  });

  test('Conversation falls back to the default title', () {
    final chat = Conversation.fromJson({
      'id': 'c1',
      'title': '  ',
      'createdAt': 5,
    });
    expect(chat.title, Conversation.defaultTitle);
    expect(chat.updatedAt, chat.createdAt);
  });

  test('AppUser derives greeting name and initials', () {
    const user = AppUser(uid: '1', email: 'z@x.com', displayName: 'Zoha');
    expect(user.firstName, 'Zoha');
    expect(user.initials, 'Z');
    const noName = AppUser(uid: '2', email: 'q@x.com', displayName: '');
    expect(noName.initials, 'Q');
    expect(noName.firstName, '');
  });
}
