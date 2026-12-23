/// Who wrote a message. Stored by [name], so never rename the values.
enum MessageRole { user, assistant }

/// One turn in a conversation.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  factory ChatMessage.user(String content, {DateTime? at}) =>
      _create(MessageRole.user, content, at);

  factory ChatMessage.assistant(String content, {DateTime? at}) =>
      _create(MessageRole.assistant, content, at);

  static ChatMessage _create(MessageRole role, String content, DateTime? at) {
    final time = at ?? DateTime.now();
    return ChatMessage(
      // Microsecond timestamps plus role keep ids unique within a chat
      // without adding a uuid dependency.
      id: '${time.microsecondsSinceEpoch}-${role.name}',
      role: role,
      content: content,
      createdAt: time,
    );
  }

  final String id;
  final MessageRole role;
  final String content;
  final DateTime createdAt;

  bool get isUser => role == MessageRole.user;

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.name,
    'content': content,
    'createdAt': createdAt.millisecondsSinceEpoch,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      // Unknown roles fall back to assistant so a bad record can't crash
      // the chat screen.
      role: MessageRole.values.firstWhere(
        (role) => role.name == json['role'],
        orElse: () => MessageRole.assistant,
      ),
      content: json['content'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChatMessage &&
      other.id == id &&
      other.role == role &&
      other.content == content &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, role, content, createdAt);
}
