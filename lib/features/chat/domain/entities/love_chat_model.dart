import 'package:uuid/uuid.dart';

/// Whether one of your messages has reached the server (audit F-07). The
/// partner's messages, and anything loaded from the server, are [sent].
enum ChatSendStatus {
  sent,

  /// On its way.
  sending,

  /// Didn't arrive. It stays in the outbox: retried after every reconnect,
  /// or when tapped.
  failed,
}

class LoveChatMessage {
  final String id;
  final String senderId; // 'you' or 'partner'
  final String senderName;
  final String content;
  final DateTime createdAt;
  final bool isPinned;
  final ChatSendStatus status;

  /// Whether it still has to reach the server.
  bool get isUnsent => status != ChatSendStatus.sent;

  LoveChatMessage({
    String? id,
    required this.senderId,
    required this.senderName,
    required this.content,
    DateTime? createdAt,
    this.isPinned = false,
    this.status = ChatSendStatus.sent,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  LoveChatMessage copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? content,
    DateTime? createdAt,
    bool? isPinned,
    ChatSendStatus? status,
  }) {
    return LoveChatMessage(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      isPinned: isPinned ?? this.isPinned,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'senderId': senderId,
    'senderName': senderName,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    'isPinned': isPinned,
    'status': status.name,
  };

  factory LoveChatMessage.fromJson(Map<String, dynamic> json) {
    return LoveChatMessage(
      id: json['id'] as String?,
      senderId: json['senderId'] as String? ?? 'you',
      senderName: json['senderName'] as String? ?? 'Me',
      content: json['content'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String).toLocal()
          : DateTime.now(),
      isPinned: json['isPinned'] as bool? ?? false,
      // A message cached mid-send didn't finish then: it's failed, and the
      // outbox retries it.
      status: switch (json['status']) {
        'sending' || 'failed' => ChatSendStatus.failed,
        _ => ChatSendStatus.sent,
      },
    );
  }
}
