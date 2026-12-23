import '../models/chat_message.dart';
import '../models/conversation.dart';

/// Persistence for a user's conversations.
///
/// Every method is scoped by `uid`, so one user's chats can never be read
/// through another user's session, whichever backend is used.
abstract interface class ChatRepository {
  /// Conversations newest first; emits again whenever one changes.
  Stream<List<Conversation>> watchConversations(String uid);

  /// Messages of one conversation, oldest first.
  Future<List<ChatMessage>> loadMessages(String uid, String conversationId);

  Future<Conversation> createConversation(
    String uid, {
    String title = Conversation.defaultTitle,
  });

  /// Appends [message] and bumps the conversation's `updatedAt`.
  Future<void> addMessage(
    String uid,
    String conversationId,
    ChatMessage message,
  );

  Future<void> renameConversation(
    String uid,
    String conversationId,
    String title,
  );

  Future<void> deleteConversation(String uid, String conversationId);

  /// Removes every conversation of [uid]; used when deleting an account.
  Future<void> deleteAll(String uid);
}
