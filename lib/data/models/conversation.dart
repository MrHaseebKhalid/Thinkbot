/// Summary of one chat thread, as shown in the history drawer.
///
/// Messages are loaded separately (see `ChatRepository.loadMessages`), so
/// the drawer can list hundreds of chats without pulling every message.
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Title used until the AI suggests a better one.
  static const String defaultTitle = 'New chat';

  final String id;
  final String title;
  final DateTime createdAt;

  /// Bumped on every new message; the drawer sorts by it.
  final DateTime updatedAt;

  bool get hasDefaultTitle => title == defaultTitle;

  Conversation copyWith({String? title, DateTime? updatedAt}) {
    return Conversation(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
  };

  factory Conversation.fromJson(Map<String, dynamic> json) {
    DateTime time(Object? value) =>
        DateTime.fromMillisecondsSinceEpoch((value as num?)?.toInt() ?? 0);
    return Conversation(
      id: json['id'] as String,
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? json['title'] as String
          : defaultTitle,
      createdAt: time(json['createdAt']),
      updatedAt: time(json['updatedAt'] ?? json['createdAt']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Conversation &&
      other.id == id &&
      other.title == title &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, title, createdAt, updatedAt);
}
