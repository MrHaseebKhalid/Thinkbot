import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_failure.dart';
import '../../data/models/chat_message.dart';
import '../../data/models/conversation.dart';
import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/chat_repository.dart';

/// State for the chat screen and the history drawer.
///
/// Holds the user's conversation list, the open conversation's messages and
/// the in-flight request. A conversation is only created when the first
/// message is sent, so opening the app never leaves empty "New chat"
/// entries behind.
class ChatController extends ChangeNotifier {
  ChatController({
    required ChatRepository chats,
    required AiRepository ai,
    this.revealInterval = const Duration(milliseconds: 30),
  }) : _chats = chats,
       _ai = ai;

  final ChatRepository _chats;
  final AiRepository _ai;

  /// Delay between revealed words of a new answer. Zero turns it off.
  final Duration revealInterval;

  String? _uid;
  StreamSubscription<List<Conversation>>? _conversationsSub;

  List<Conversation> _conversations = const [];
  String? _activeId;
  List<ChatMessage> _messages = const [];
  bool _sending = false;
  bool _loadingMessages = false;
  AppFailure? _error;

  // Word-by-word reveal of the newest answer.
  Timer? _revealTimer;
  String? _revealId;
  List<String> _revealWords = const [];
  int _revealCount = 0;

  /// Incremented whenever the open chat changes, so a reply that arrives
  /// after the user moved on is dropped instead of landing in the wrong
  /// conversation.
  int _generation = 0;

  List<Conversation> get conversations => _conversations;
  String? get activeConversationId => _activeId;
  List<ChatMessage> get messages => _messages;
  bool get isSending => _sending;
  bool get isLoadingMessages => _loadingMessages;
  bool get isRevealing => _revealId != null;

  /// `true` while a reply is being fetched or revealed; input is locked.
  bool get isBusy => _sending || isRevealing;

  /// The last send failure, shown inline with a retry button.
  AppFailure? get error => _error;
  bool get isAiAvailable => _ai.isAvailable;
  bool get hasMessages => _messages.isNotEmpty;

  Conversation? get activeConversation {
    for (final conversation in _conversations) {
      if (conversation.id == _activeId) return conversation;
    }
    return null;
  }

  /// Text to render for [message]: the partially revealed answer while it
  /// is animating, otherwise its full content.
  String displayTextFor(ChatMessage message) {
    if (message.id != _revealId) return message.content;
    return _revealWords.take(_revealCount).join(' ');
  }

  /// Switches the controller to [uid]'s data, or clears it on sign-out.
  void attachUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _conversationsSub?.cancel();
    _conversations = const [];
    _resetActive();
    if (uid != null) {
      _conversationsSub = _chats.watchConversations(uid).listen((items) {
        _conversations = items;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /// Leaves the current chat; the next message starts a new one.
  void startNewChat() {
    _resetActive();
    notifyListeners();
  }

  Future<void> openConversation(String id) async {
    final uid = _uid;
    if (uid == null || id == _activeId) return;
    _resetActive();
    _activeId = id;
    _loadingMessages = true;
    notifyListeners();
    final generation = _generation;
    try {
      final loaded = await _chats.loadMessages(uid, id);
      if (generation != _generation) return;
      _messages = loaded;
    } finally {
      if (generation == _generation) {
        _loadingMessages = false;
        notifyListeners();
      }
    }
  }

  /// Sends [text] and waits for the reply. Failures are stored in [error]
  /// rather than thrown, because they are shown inside the chat.
  Future<void> send(String text) async {
    final uid = _uid;
    final content = text.trim();
    if (uid == null || content.isEmpty || isBusy) return;

    final generation = _generation;
    _error = null;
    _sending = true;
    final message = ChatMessage.user(content);
    _messages = [..._messages, message];
    final history = _messages;
    notifyListeners();

    try {
      final isFirstMessage = _activeId == null;
      final conversationId =
          _activeId ?? (await _chats.createConversation(uid)).id;
      // The user may have switched chats while the conversation was being
      // created; only adopt it if this send is still current.
      if (generation == _generation) _activeId = conversationId;
      await _chats.addMessage(uid, conversationId, message);
      if (isFirstMessage) _nameConversation(uid, conversationId, content);
      await _requestReply(uid, conversationId, history, generation);
    } on AppFailure catch (failure) {
      if (generation == _generation) _error = failure;
    } catch (error) {
      debugPrint('Sending failed: $error');
      if (generation == _generation) _error = AppFailure.unknown;
    } finally {
      if (generation == _generation) {
        _sending = false;
        notifyListeners();
      }
    }
  }

  /// Asks again for a reply to the last message after a failure.
  Future<void> retry() async {
    final uid = _uid;
    final conversationId = _activeId;
    if (uid == null || conversationId == null || isBusy) return;
    if (_messages.isEmpty || !_messages.last.isUser) return;

    final generation = _generation;
    _error = null;
    _sending = true;
    notifyListeners();
    try {
      await _requestReply(uid, conversationId, _messages, generation);
    } on AppFailure catch (failure) {
      if (generation == _generation) _error = failure;
    } finally {
      if (generation == _generation) {
        _sending = false;
        notifyListeners();
      }
    }
  }

  /// Shows the rest of the answer immediately.
  void skipReveal() {
    if (!isRevealing) return;
    _finishReveal();
    notifyListeners();
  }

  Future<void> renameConversation(String id, String title) async {
    final uid = _uid;
    final clean = title.trim();
    if (uid == null || clean.isEmpty) return;
    await _chats.renameConversation(uid, id, clean);
  }

  Future<void> deleteConversation(String id) async {
    final uid = _uid;
    if (uid == null) return;
    if (id == _activeId) startNewChat();
    await _chats.deleteConversation(uid, id);
  }

  /// Removes every chat of [uid]; used when the account is deleted.
  Future<void> deleteAllFor(String uid) => _chats.deleteAll(uid);

  // --- internals -----------------------------------------------------------

  /// Gets the answer to [history] and stores it in [conversationId]. The
  /// history is passed in, not read from state, because the user may open
  /// another chat while the request is in flight.
  Future<void> _requestReply(
    String uid,
    String conversationId,
    List<ChatMessage> history,
    int generation,
  ) async {
    final reply = await _ai.reply(history);
    final answer = ChatMessage.assistant(reply);
    await _chats.addMessage(uid, conversationId, answer);
    // Saved either way; only shown if the user is still in this chat.
    if (generation != _generation) return;
    _messages = [..._messages, answer];
    _startReveal(answer);
  }

  /// Fire-and-forget: a missing title only means "New chat" stays.
  void _nameConversation(String uid, String conversationId, String first) {
    _ai
        .suggestTitle(first)
        .then((title) async {
          if (title != null) {
            await _chats.renameConversation(uid, conversationId, title);
          }
        })
        .catchError((Object error) {
          debugPrint('Could not name chat: $error');
        });
  }

  void _startReveal(ChatMessage answer) {
    _finishReveal();
    if (revealInterval == Duration.zero) return;
    _revealId = answer.id;
    _revealWords = answer.content.split(' ');
    _revealCount = 0;
    _revealTimer = Timer.periodic(revealInterval, (_) {
      // Several words per tick keeps long answers from dragging on.
      _revealCount += 3;
      if (_revealCount >= _revealWords.length) _finishReveal();
      notifyListeners();
    });
  }

  void _finishReveal() {
    _revealTimer?.cancel();
    _revealTimer = null;
    _revealId = null;
    _revealWords = const [];
    _revealCount = 0;
  }

  void _resetActive() {
    _generation++;
    _finishReveal();
    _activeId = null;
    _messages = const [];
    _sending = false;
    _loadingMessages = false;
    _error = null;
  }

  @override
  void dispose() {
    _conversationsSub?.cancel();
    _revealTimer?.cancel();
    super.dispose();
  }
}
