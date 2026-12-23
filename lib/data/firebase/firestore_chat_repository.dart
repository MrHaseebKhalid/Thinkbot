import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../repositories/chat_repository.dart';

/// [ChatRepository] backed by Cloud Firestore.
///
/// Layout (enforced by `firestore.rules`):
/// `users/{uid}/conversations/{id}` holds the summary and
/// `users/{uid}/conversations/{id}/messages/{messageId}` holds each turn.
/// Firestore's offline cache keeps chats readable without a connection.
class FirestoreChatRepository implements ChatRepository {
  FirestoreChatRepository([FirebaseFirestore? firestore])
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _conversations(String uid) =>
      _db.collection('users').doc(uid).collection('conversations');

  CollectionReference<Map<String, dynamic>> _messages(
    String uid,
    String conversationId,
  ) => _conversations(uid).doc(conversationId).collection('messages');

  @override
  Stream<List<Conversation>> watchConversations(String uid) {
    return _conversations(uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => Conversation.fromJson({...doc.data(), 'id': doc.id}),
              )
              .toList(),
        );
  }

  @override
  Future<List<ChatMessage>> loadMessages(
    String uid,
    String conversationId,
  ) async {
    final snapshot = await _messages(
      uid,
      conversationId,
    ).orderBy('createdAt').get();
    return snapshot.docs
        .map((doc) => ChatMessage.fromJson({...doc.data(), 'id': doc.id}))
        .toList();
  }

  @override
  Future<Conversation> createConversation(
    String uid, {
    String title = Conversation.defaultTitle,
  }) async {
    final now = DateTime.now();
    final ref = _conversations(uid).doc();
    final conversation = Conversation(
      id: ref.id,
      title: title,
      createdAt: now,
      updatedAt: now,
    );
    // The id is the document id, so it isn't stored as a field.
    await ref.set(conversation.toJson()..remove('id'));
    return conversation;
  }

  @override
  Future<void> addMessage(
    String uid,
    String conversationId,
    ChatMessage message,
  ) async {
    // One batch, so a chat never shows a new message without its bumped
    // timestamp (or the other way round).
    final batch = _db.batch()
      ..set(
        _messages(uid, conversationId).doc(message.id),
        message.toJson()..remove('id'),
      )
      ..update(_conversations(uid).doc(conversationId), {
        'updatedAt': message.createdAt.millisecondsSinceEpoch,
      });
    await batch.commit();
  }

  @override
  Future<void> renameConversation(
    String uid,
    String conversationId,
    String title,
  ) {
    return _conversations(
      uid,
    ).doc(conversationId).update({'title': title.trim()});
  }

  @override
  Future<void> deleteConversation(String uid, String conversationId) async {
    // Firestore doesn't delete subcollections with their parent, so the
    // messages are removed explicitly first.
    await _deleteAll(_messages(uid, conversationId));
    await _conversations(uid).doc(conversationId).delete();
  }

  @override
  Future<void> deleteAll(String uid) async {
    final snapshot = await _conversations(uid).get();
    for (final doc in snapshot.docs) {
      await deleteConversation(uid, doc.id);
    }
  }

  /// Deletes a collection in batches within Firestore's 500-write limit.
  Future<void> _deleteAll(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snapshot = await query.limit(400).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }
}
