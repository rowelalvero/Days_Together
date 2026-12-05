import 'package:days_together/core/constants/tables.dart';
import 'package:days_together/features/deletion_requests/domain/entities/deletion_request.dart';

/// The kinds of item a partner can ask the other to delete. Chat messages,
/// note-its and memory notes are not here: only their author deletes them.
enum DeletableKind {
  memory(Tables.timelineItems, 'memory'),
  bucketListItem(Tables.bucketList, 'bucket list item'),
  calendarEvent(Tables.calendarEvents, 'event'),
  timeCapsule(Tables.timeCapsules, 'time capsule'),
  topicCard(Tables.topicCards, 'card');

  const DeletableKind(this.table, this.noun);

  /// The table the item lives in, as `request_deletion` expects it.
  final String table;

  /// What to call one, in sentences ("Ask Sam to delete this memory").
  final String noun;

  static DeletableKind? fromTable(String table) {
    for (final kind in values) {
      if (kind.table == table) return kind;
    }
    return null;
  }
}

/// How asking to delete an item went.
enum DeletionRequestResult {
  /// Sent; the author will see it in their requests.
  requested,

  /// A request for this item was already waiting.
  alreadyPending,

  /// The item is the caller's own (or has no recorded author): delete it
  /// directly instead.
  deleteDirectly,

  failed;

  /// A one-line confirmation for a snackbar.
  String message(String partnerName) => switch (this) {
    requested => 'Asked $partnerName to delete it',
    alreadyPending => 'Already waiting for $partnerName',
    deleteDirectly => 'You can delete this one yourself',
    failed => "Couldn't send the request. Try again.",
  };
}

class DeletionRequestsState {
  const DeletionRequestsState({
    this.requests = const [],
    this.isLoading = true,
  });

  /// The couple's requests, newest first: pending ones in both directions,
  /// and declined ones until their requester dismisses them.
  final List<DeletionRequest> requests;
  final bool isLoading;

  /// Requests waiting for [userId]'s answer.
  List<DeletionRequest> incoming(String? userId) => [
    for (final r in requests)
      if (r.authorId == userId && !r.isDeclined) r,
  ];

  /// Requests [userId] made: still pending, or declined.
  List<DeletionRequest> outgoing(String? userId) => [
    for (final r in requests)
      if (r.requestedBy == userId) r,
  ];

  /// Whether a request to delete this item is waiting for an answer.
  bool isPending(DeletableKind kind, String targetId) => requests.any(
    (r) => r.kind == kind && r.targetId == targetId && !r.isDeclined,
  );

  DeletionRequestsState copyWith({
    List<DeletionRequest>? requests,
    bool? isLoading,
  }) => DeletionRequestsState(
    requests: requests ?? this.requests,
    isLoading: isLoading ?? this.isLoading,
  );
}
