import 'dart:async';

import 'package:think_bot/core/errors/app_failure.dart';
import 'package:think_bot/data/models/app_user.dart';
import 'package:think_bot/data/models/chat_message.dart';
import 'package:think_bot/data/models/conversation.dart';
import 'package:think_bot/data/repositories/ai_repository.dart';
import 'package:think_bot/data/repositories/auth_repository.dart';
import 'package:think_bot/data/repositories/chat_repository.dart';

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

/// In-memory auth for widget tests (no disk I/O inside the fake clock).
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.requiresEmailVerification = false});

  @override
  final bool requiresEmailVerification;

  final _controller = StreamController<AppUser?>.broadcast();
  final Map<String, String> _passwords = {};
  final Map<String, AppUser> _users = {};
  AppUser? _current;

  @override
  AppUser? get currentUser => _current;

  @override
  bool get supportsPasswordReset => true;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  AppUser _emit(AppUser? user) {
    _current = user;
    _controller.add(user);
    return user ?? const AppUser(uid: '', email: '', displayName: '');
  }

  @override
  Future<AppUser> signUp({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final user = AppUser(
      uid: 'uid-${_users.length + 1}',
      email: email,
      displayName: displayName,
      emailVerified: !requiresEmailVerification,
    );
    _users[email] = user;
    _passwords[email] = password;
    return _emit(user);
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    if (_passwords[email] != password) {
      throw const AppFailure('Incorrect email or password.');
    }
    return _emit(_users[email]);
  }

  @override
  Future<void> confirmPassword(String password) async {
    if (_passwords[_current?.email] != password) {
      throw const AppFailure('Your current password is incorrect.');
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await confirmPassword(currentPassword);
    _passwords[_current!.email] = newPassword;
  }

  @override
  Future<void> deleteAccount({required String password}) async {
    await confirmPassword(password);
    _users.remove(_current!.email);
    _emit(null);
  }

  @override
  Future<AppUser?> reloadUser() async => _current;

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async => _emit(null);

  @override
  Future<AppUser> updateDisplayName(String displayName) async =>
      _emit(_current!.copyWith(displayName: displayName));
}

/// In-memory chat storage for widget tests.
class FakeChatRepository implements ChatRepository {
  final Map<String, Conversation> _chats = {};
  final Map<String, List<ChatMessage>> _messages = {};
  final _changes = StreamController<void>.broadcast();
  int _ids = 0;

  List<Conversation> _list() =>
      _chats.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  @override
  Stream<List<Conversation>> watchConversations(String uid) async* {
    yield _list();
    yield* _changes.stream.map((_) => _list());
  }

  @override
  Future<Conversation> createConversation(
    String uid, {
    String title = Conversation.defaultTitle,
  }) async {
    final now = DateTime.now();
    final chat = Conversation(
      id: 'c${_ids++}',
      title: title,
      createdAt: now,
      updatedAt: now,
    );
    _chats[chat.id] = chat;
    _messages[chat.id] = [];
    _changes.add(null);
    return chat;
  }

  @override
  Future<void> addMessage(String uid, String id, ChatMessage message) async {
    _messages[id]!.add(message);
    _chats[id] = _chats[id]!.copyWith(updatedAt: message.createdAt);
    _changes.add(null);
  }

  @override
  Future<List<ChatMessage>> loadMessages(String uid, String id) async =>
      List.of(_messages[id] ?? const []);

  @override
  Future<void> renameConversation(String uid, String id, String title) async {
    _chats[id] = _chats[id]!.copyWith(title: title);
    _changes.add(null);
  }

  @override
  Future<void> deleteConversation(String uid, String id) async {
    _chats.remove(id);
    _messages.remove(id);
    _changes.add(null);
  }

  @override
  Future<void> deleteAll(String uid) async {
    _chats.clear();
    _messages.clear();
    _changes.add(null);
  }
}
