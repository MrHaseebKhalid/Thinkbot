import 'package:flutter_test/flutter_test.dart';
import 'package:think_bot/data/ai/chat_history.dart';
import 'package:think_bot/data/models/chat_message.dart';

void main() {
  group('ChatHistory.trimForRequest', () {
    test('keeps short chats unchanged', () {
      final history = [
        ChatMessage.user('Hi'),
        ChatMessage.assistant('Hello'),
        ChatMessage.user('How are you?'),
      ];
      expect(ChatHistory.trimForRequest(history), history);
    });

    test('drops the oldest turns beyond the message limit', () {
      final history = [
        for (var i = 0; i < 60; i++)
          i.isEven ? ChatMessage.user('q$i') : ChatMessage.assistant('a$i'),
      ];
      final trimmed = ChatHistory.trimForRequest(history);
      expect(trimmed.length, lessThanOrEqualTo(ChatHistory.maxMessages));
      expect(trimmed.last.content, 'a59');
      // Always opens on a user turn.
      expect(trimmed.first.isUser, isTrue);
    });

    test('respects the character budget and skips empty turns', () {
      final big = 'x' * 30000;
      final history = [
        ChatMessage.user(big),
        ChatMessage.assistant(''),
        ChatMessage.user(big),
      ];
      final trimmed = ChatHistory.trimForRequest(history);
      expect(trimmed, hasLength(1));
      expect(trimmed.single.isUser, isTrue);
    });
  });

  group('ChatHistory.cleanTitle', () {
    test('strips quotes, punctuation and extra lines', () {
      expect(
        ChatHistory.cleanTitle('"Flutter State Tips!"\nMore'),
        'Flutter State Tips',
      );
    });

    test('caps the number of words', () {
      expect(
        ChatHistory.cleanTitle('one two three four five six seven'),
        'one two three four five',
      );
    });

    test('returns null when nothing usable remains', () {
      expect(ChatHistory.cleanTitle(null), isNull);
      expect(ChatHistory.cleanTitle('  ...  '), isNull);
    });
  });
}
