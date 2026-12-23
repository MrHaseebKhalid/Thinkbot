import 'dart:async';
import 'dart:math';

import 'package:hive/hive.dart';

import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../repositories/chat_repository.dart';

/// Stores conversations on the device with Hive.
///
/// Records are plain JSON maps keyed `"<uid>/<conversationId>"`, so no
/// generated adapters are needed and one user's chats are never mixed with
/// another's. Each record holds the summary and its messages together;
/// local chats are small enough that this stays fast.
class LocalChatRepository implements ChatRepository {
  LocalChatRepository(this._box);

  static const String boxName = 'local_conversations';

  final Box<dynamic> _box;

  static Future<LocalChatRepository> open() async =>
      LocalChatRepository(await Hive.openBox<dynamic>(boxName));

  @override
  Stream<List<Conversation>> watchConversations(String uid) {
    // Subscribe to Hive before emitting the first snapshot, so a write that
    // lands right after listening is never missed.
    StreamSubscription<BoxEvent>? subscription;
    late final StreamController<List<Conversation>> controller;
    controller = StreamController<List<Conversation>>(
      onListen: () {
        subscription = _box
            .watch()
            .where((event) => '${event.key}'.startsWith('$uid/'))
            .listen((_) => controller.add(_list(uid)));
        controller.add(_list(uid));
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<ChatMessage>> loadMessages(
    String uid,
    String conversationId,
  ) async {
    final record = _read(uid, conversationId);
    if (record == null) return const [];
    final raw = (record['messages'] as List?) ?? const [];
    return raw
        .map((item) => ChatMessage.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  @override
  Future<Conversation> createConversation(
    String uid, {
    String title = Conversation.defaultTitle,
  }) async {
    final now = DateTime.now();
    final conversation = Conversation(
      id: _newId(now),
      title: title,
      createdAt: now,
      updatedAt: now,
    );
    await _box.put(_key(uid, conversation.id), {
      ...conversation.toJson(),
      'messages': <Map<String, dynamic>>[],
    });
    return conversation;
  }

  @override
  Future<void> addMessage(
    String uid,
    String conversationId,
    ChatMessage message,
  ) async {
    final record = _require(uid, conversationId);
    final messages = [
      ...((record['messages'] as List?) ?? const []),
      message.toJson(),
    ];
    await _box.put(_key(uid, conversationId), {
      ...record,
      'messages': messages,
      'updatedAt': message.createdAt.millisecondsSinceEpoch,
    });
  }

  @override
  Future<void> renameConversation(
    String uid,
    String conversationId,
    String title,
  ) async {
    final record = _require(uid, conversationId);
    await _box.put(_key(uid, conversationId), {
      ...record,
      'title': title.trim(),
    });
  }

  @override
  Future<void> deleteConversation(String uid, String conversationId) =>
      _box.delete(_key(uid, conversationId));

  @override
  Future<void> deleteAll(String uid) =>
      _box.deleteAll(_box.keys.where((key) => '$key'.startsWith('$uid/')));

  // --- helpers -------------------------------------------------------------

  String _key(String uid, String conversationId) => '$uid/$conversationId';

  Map<String, dynamic>? _read(String uid, String conversationId) {
    final raw = _box.get(_key(uid, conversationId));
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Map<String, dynamic> _require(String uid, String conversationId) {
    final record = _read(uid, conversationId);
    if (record == null) {
      throw StateError('Conversation $conversationId not found');
    }
    return record;
  }

  List<Conversation> _list(String uid) {
    final conversations = _box.keys
        .where((key) => '$key'.startsWith('$uid/'))
        .map((key) => _box.get(key))
        .whereType<Map>()
        .map((raw) => Conversation.fromJson(Map<String, dynamic>.from(raw)))
        .toList();
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return conversations;
  }

  // Time-ordered id with a random suffix, unique even for chats created in
  // the same millisecond.
  String _newId(DateTime now) {
    final suffix = Random().nextInt(1 << 32).toRadixString(36);
    return '${now.millisecondsSinceEpoch.toRadixString(36)}$suffix';
  }
}
