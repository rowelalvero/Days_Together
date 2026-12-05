class TopicCard {
  final String id;
  final String category;
  final String question;
  final bool isCustom;
  final bool isLiked;

  /// Who created it, or null when no author was recorded (items from before
  /// authorship, a deleted account's items, or ones not synced yet).
  final String? createdBy;

  /// Whether [userId]'s partner created it. Only the author may change or
  /// delete such an item; the partner asks through a deletion request.
  bool isPartners(String? userId) =>
      createdBy != null && userId != null && createdBy != userId;

  TopicCard({
    required this.id,
    required this.category,
    required this.question,
    this.isCustom = false,
    this.isLiked = false,
    this.createdBy,
  });

  TopicCard copyWith({
    String? id,
    String? category,
    String? question,
    bool? isCustom,
    bool? isLiked,
  }) {
    return TopicCard(
      id: id ?? this.id,
      category: category ?? this.category,
      question: question ?? this.question,
      isCustom: isCustom ?? this.isCustom,
      isLiked: isLiked ?? this.isLiked,
      createdBy: createdBy,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category': category,
      'question': question,
      'isCustom': isCustom,
      'isLiked': isLiked,
      'createdBy': createdBy,
    };
  }

  factory TopicCard.fromJson(Map<String, dynamic> json) {
    return TopicCard(
      id: json['id'] ?? '',
      category: json['category'] ?? '',
      question: json['question'] ?? '',
      isCustom: json['isCustom'] ?? false,
      isLiked: json['isLiked'] ?? false,
      createdBy: json['createdBy'] as String?,
    );
  }
}
