import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';

/// One partner's request to delete an item the other created. The author
/// approves (the item is deleted) or declines (the request stays, marked
/// declined, until its requester dismisses it).
class DeletionRequest {
  const DeletionRequest({
    required this.id,
    required this.kind,
    required this.targetId,
    required this.itemLabel,
    required this.requestedBy,
    required this.authorId,
    required this.isDeclined,
    required this.createdAt,
  });

  final String id;
  final DeletableKind kind;
  final String targetId;

  /// What the item was called when the request was made.
  final String itemLabel;
  final String requestedBy;
  final String authorId;
  final bool isDeclined;
  final DateTime createdAt;

  /// Parses a `deletion_requests` row; null for a kind this build doesn't
  /// know.
  static DeletionRequest? fromRow(Map<String, dynamic> row) {
    final kind = DeletableKind.fromTable(row['target_table'] as String? ?? '');
    if (kind == null) return null;
    return DeletionRequest(
      id: row['id'] as String,
      kind: kind,
      targetId: row['target_id'] as String,
      itemLabel: row['item_label'] as String? ?? '',
      requestedBy: row['requested_by'] as String,
      authorId: row['author_id'] as String,
      isDeclined: row['status'] == 'declined',
      createdAt: row['created_at'] != null
          ? DateTime.parse(row['created_at'] as String).toLocal()
          : DateTime.now(),
    );
  }
}
