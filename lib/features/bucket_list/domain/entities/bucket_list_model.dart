import 'package:uuid/uuid.dart';

class BucketListItem {
  final String id;
  final String title;
  final bool isCompleted;
  final DateTime? completedAt;
  final int order;
  final DateTime createdAt;
  final DateTime? scheduledAt; // Added optional date/time

  /// Who created it, or null when no author was recorded (items from before
  /// authorship, a deleted account's items, or ones not synced yet).
  final String? createdBy;

  /// Whether [userId]'s partner created it. Only the author may change or
  /// delete such an item; the partner asks through a deletion request.
  bool isPartners(String? userId) =>
      createdBy != null && userId != null && createdBy != userId;

  BucketListItem({
    String? id,
    required this.title,
    this.isCompleted = false,
    this.completedAt,
    required this.order,
    DateTime? createdAt,
    this.scheduledAt,
    this.createdBy,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  BucketListItem copyWith({
    String? id,
    String? title,
    bool? isCompleted,
    DateTime? completedAt,
    int? order,
    DateTime? createdAt,
    Object? scheduledAt = _unset, // Using sentinel for nullable
  }) {
    return BucketListItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      order: order ?? this.order,
      createdAt: createdAt ?? this.createdAt,
      scheduledAt: identical(scheduledAt, _unset)
          ? this.scheduledAt
          : scheduledAt as DateTime?,
      createdBy: createdBy,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'isCompleted': isCompleted,
    'completedAt': completedAt?.toIso8601String(),
    'order': order,
    'createdAt': createdAt.toIso8601String(),
    'scheduledAt': scheduledAt?.toIso8601String(),
    'createdBy': createdBy,
  };

  factory BucketListItem.fromJson(Map<String, dynamic> json) {
    return BucketListItem(
      id: json['id'] as String?,
      title: json['title'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'] as String)
          : null,
      order: json['order'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      scheduledAt: json['scheduledAt'] != null
          ? DateTime.parse(json['scheduledAt'] as String)
          : null,
      createdBy: json['createdBy'] as String?,
    );
  }
}

const Object _unset = Object();
