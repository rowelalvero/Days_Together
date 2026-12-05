import 'package:uuid/uuid.dart';

class TimeCapsule {
  final String id;
  final String message;
  final DateTime openDate;
  final bool isOpened;
  final DateTime createdAt;

  /// Who created it, or null when no author was recorded (items from before
  /// authorship, a deleted account's items, or ones not synced yet).
  final String? createdBy;

  /// Whether [userId]'s partner created it. Only the author may change or
  /// delete such an item; the partner asks through a deletion request.
  bool isPartners(String? userId) =>
      createdBy != null && userId != null && createdBy != userId;

  TimeCapsule({
    String? id,
    required this.message,
    required this.openDate,
    this.isOpened = false,
    DateTime? createdAt,
    this.createdBy,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  bool get canOpen =>
      DateTime.now().isAfter(openDate) ||
      DateTime.now().year == openDate.year &&
          DateTime.now().month == openDate.month &&
          DateTime.now().day == openDate.day;

  Duration get timeUntilOpen => openDate.difference(DateTime.now());

  TimeCapsule copyWith({
    String? id,
    String? message,
    DateTime? openDate,
    bool? isOpened,
    DateTime? createdAt,
  }) {
    return TimeCapsule(
      id: id ?? this.id,
      message: message ?? this.message,
      openDate: openDate ?? this.openDate,
      isOpened: isOpened ?? this.isOpened,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'message': message,
    'openDate': openDate.toIso8601String(),
    'isOpened': isOpened,
    'createdAt': createdAt.toIso8601String(),
    'createdBy': createdBy,
  };

  factory TimeCapsule.fromJson(Map<String, dynamic> json) {
    return TimeCapsule(
      id: json['id'] as String?,
      message: json['message'] as String? ?? '',
      openDate: DateTime.parse(json['openDate'] as String),
      isOpened: json['isOpened'] as bool? ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      createdBy: json['createdBy'] as String?,
    );
  }
}
