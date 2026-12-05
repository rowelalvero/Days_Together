import 'package:uuid/uuid.dart';

/// Sentinel value used to distinguish "not provided" from "explicitly null"
/// in [TimelineItemData.copyWith] for nullable fields. This lets callers
/// clear a previously-set nullable field.
const Object _unset = Object();

class CommentData {
  final String id;
  final String authorName;
  final String content;
  final DateTime date;
  final bool isPinned;

  /// The author's user id, stamped by the server when the note is added.
  /// Null for notes written before authorship was recorded -- those either
  /// partner may delete.
  final String? authorId;

  CommentData({
    String? id,
    required this.authorName,
    required this.content,
    required this.date,
    this.isPinned = false,
    this.authorId,
  }) : id = id ?? const Uuid().v4();

  /// Whether [userId]'s partner wrote it: only its author may delete it.
  bool isPartners(String? userId) =>
      authorId != null && userId != null && authorId != userId;

  CommentData copyWith({
    String? id,
    String? authorName,
    String? content,
    DateTime? date,
    bool? isPinned,
  }) {
    return CommentData(
      id: id ?? this.id,
      authorName: authorName ?? this.authorName,
      content: content ?? this.content,
      date: date ?? this.date,
      isPinned: isPinned ?? this.isPinned,
      authorId: authorId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'authorName': authorName,
    'content': content,
    'date': date.toIso8601String(),
    'isPinned': isPinned,
    'authorId': ?authorId,
  };

  factory CommentData.fromJson(Map<String, dynamic> json) {
    return CommentData(
      id: json['id'] as String?,
      authorName: json['authorName'] as String? ?? 'Someone',
      content: json['content'] as String? ?? '',
      date: DateTime.parse(json['date'] as String),
      isPinned: json['isPinned'] as bool? ?? false,
      authorId: json['authorId'] as String?,
    );
  }
}

class TimelineItemData {
  final String id;
  final String title;
  final String description;
  final String? location; // New field for where it happened
  final String? imagePath;
  final String? networkImageUrl;
  final DateTime date;
  final bool isImageCard;
  final int position;
  final String mood;

  /// The memory's photos in order, cover first, at most [maxPhotos]. Each
  /// entry is an encrypted Storage path (`couples/<id>/timeline/...`, what
  /// syncs) or, before upload, an absolute local file path. Read through
  /// [photoRefs], which also covers memories saved before multi-photo.
  final List<String> photoUrls;
  final bool isPinned; // Featured on widget
  final List<CommentData> comments;

  /// Who created the memory, or null when no author was recorded (memories
  /// from before authorship, a deleted account's, or ones not synced yet).
  final String? createdBy;

  /// The server's edit counter for the memory's content (bumped by a
  /// trigger on every content change). An edit is saved only if it is
  /// still the version the edit started from, so a stale copy can't
  /// overwrite a newer one (audit F-06).
  final int version;

  /// Whether [userId]'s partner created it. Only the author may change or
  /// delete it; the partner asks through a deletion request.
  bool isPartners(String? userId) =>
      createdBy != null && userId != null && createdBy != userId;

  TimelineItemData({
    String? id,
    required this.title,
    required this.description,
    this.location,
    this.imagePath,
    this.networkImageUrl,
    required this.date,
    required this.isImageCard,
    required this.position,
    this.mood = '😍',
    this.photoUrls = const [],
    this.isPinned = false,
    this.comments = const [],
    this.createdBy,
    this.version = 1,
  }) : id = id ?? const Uuid().v4();

  /// How many photos one memory can hold.
  static const int maxPhotos = 3;

  /// True for a not-yet-uploaded photo (an absolute local file path), false
  /// for a Storage path or URL.
  static bool isLocalRef(String ref) =>
      ref.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(ref);

  /// This memory's photos, cover first. Memories saved before multi-photo
  /// have only [networkImageUrl] (Storage) and/or [imagePath] (local file):
  /// they read as a single photo.
  List<String> get photoRefs {
    if (photoUrls.isNotEmpty) return photoUrls;
    final cover = (networkImageUrl?.isNotEmpty ?? false)
        ? networkImageUrl!
        : (imagePath?.isNotEmpty ?? false)
        ? imagePath!
        : null;
    return cover == null ? const [] : [cover];
  }

  /// Returns a copy with the given fields replaced.
  ///
  /// For nullable fields ([imagePath], [networkImageUrl]) passing `null`
  /// explicitly clears the field. Pass nothing (or rely on the default
  /// sentinel) to keep the existing value.
  TimelineItemData copyWith({
    String? id,
    String? title,
    String? description,
    Object? location = _unset,
    Object? imagePath = _unset,
    Object? networkImageUrl = _unset,
    DateTime? date,
    bool? isImageCard,
    int? position,
    String? mood,
    List<String>? photoUrls,
    bool? isPinned,
    List<CommentData>? comments,
    int? version,
  }) {
    return TimelineItemData(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      location: identical(location, _unset)
          ? this.location
          : location as String?,
      imagePath: identical(imagePath, _unset)
          ? this.imagePath
          : imagePath as String?,
      networkImageUrl: identical(networkImageUrl, _unset)
          ? this.networkImageUrl
          : networkImageUrl as String?,
      date: date ?? this.date,
      isImageCard: isImageCard ?? this.isImageCard,
      position: position ?? this.position,
      mood: mood ?? this.mood,
      photoUrls: photoUrls ?? this.photoUrls,
      isPinned: isPinned ?? this.isPinned,
      comments: comments ?? this.comments,
      createdBy: createdBy,
      version: version ?? this.version,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'location': location,
    'imagePath': imagePath,
    'networkImageUrl': networkImageUrl,
    'date': date.toIso8601String(),
    'isImageCard': isImageCard,
    'position': position,
    'mood': mood,
    'photoUrls': photoUrls,
    'isPinned': isPinned,
    'comments': comments.map((c) => c.toJson()).toList(),
    'createdBy': createdBy,
    'version': version,
  };

  factory TimelineItemData.fromJson(Map<String, dynamic> json) {
    return TimelineItemData(
      id: json['id'] as String?,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      location: json['location'] as String?,
      imagePath: json['imagePath'] as String?,
      networkImageUrl: json['networkImageUrl'] as String?,
      date: DateTime.parse(json['date'] as String),
      isImageCard: json['isImageCard'] as bool? ?? false,
      position: json['position'] as int? ?? 0,
      mood: json['mood'] as String? ?? '😍',
      photoUrls: List<String>.from(json['photoUrls'] as List? ?? []),
      isPinned: json['isPinned'] as bool? ?? false,
      comments: (json['comments'] as List? ?? [])
          .map((c) => CommentData.fromJson(c as Map<String, dynamic>))
          .toList(),
      createdBy: json['createdBy'] as String?,
      version: (json['version'] as num?)?.toInt() ?? 1,
    );
  }
}
