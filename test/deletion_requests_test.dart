// Deletion requests (invariant S19): parsing, who sees what, and the
// author checks the item models expose.

import 'package:days_together/features/bucket_list/domain/entities/bucket_list_model.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';
import 'package:days_together/features/deletion_requests/domain/entities/deletion_request.dart';
import 'package:days_together/shared/models/timeline_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _me = 'user-me';
const _partner = 'user-partner';

Map<String, dynamic> _row({
  required String id,
  String table = 'bucket_list',
  String requestedBy = _partner,
  String authorId = _me,
  String status = 'pending',
  String createdAt = '2026-12-05T10:00:00Z',
}) => {
  'id': id,
  'couple_id': 'c1',
  'target_table': table,
  'target_id': 'item-$id',
  'item_label': 'Label $id',
  'requested_by': requestedBy,
  'author_id': authorId,
  'status': status,
  'created_at': createdAt,
};

void main() {
  group('DeletionRequest.fromRow', () {
    test('parses a row', () {
      final r = DeletionRequest.fromRow(_row(id: 'a', table: 'time_capsules'))!;
      expect(r.kind, DeletableKind.timeCapsule);
      expect(r.targetId, 'item-a');
      expect(r.itemLabel, 'Label a');
      expect(r.isDeclined, isFalse);
    });

    test('skips a kind this build does not know', () {
      expect(
        DeletionRequest.fromRow(_row(id: 'a', table: 'love_notes')),
        isNull,
      );
      expect(DeletionRequest.fromRow(_row(id: 'b')), isNotNull);
    });

    test('every kind maps to the table the server accepts', () {
      expect(DeletableKind.values.map((k) => k.table).toSet(), {
        'timeline_items',
        'bucket_list',
        'calendar_events',
        'time_capsules',
        'topic_cards',
      });
    });
  });

  group('DeletionRequestsState', () {
    final state = DeletionRequestsState(
      isLoading: false,
      requests: [
        DeletionRequest.fromRow(_row(id: 'in'))!,
        DeletionRequest.fromRow(_row(id: 'in-declined', status: 'declined'))!,
        DeletionRequest.fromRow(
          _row(id: 'out', requestedBy: _me, authorId: _partner),
        )!,
        DeletionRequest.fromRow(
          _row(
            id: 'out-declined',
            requestedBy: _me,
            authorId: _partner,
            status: 'declined',
          ),
        )!,
      ],
    );

    test('the author sees only pending requests to answer', () {
      expect(state.incoming(_me).map((r) => r.id), ['in']);
    });

    test('the requester sees theirs, pending and declined', () {
      expect(state.outgoing(_me).map((r) => r.id), ['out', 'out-declined']);
    });

    test('isPending ignores declined requests', () {
      expect(state.isPending(DeletableKind.bucketListItem, 'item-out'), isTrue);
      expect(
        state.isPending(DeletableKind.bucketListItem, 'item-out-declined'),
        isFalse,
      );
      expect(state.isPending(DeletableKind.memory, 'item-out'), isFalse);
    });
  });

  test('every result has a message', () {
    for (final r in DeletionRequestResult.values) {
      expect(r.message('Sam'), isNotEmpty);
    }
    expect(DeletionRequestResult.requested.message('Sam'), contains('Sam'));
  });

  group('isPartners', () {
    BucketListItem item(String? createdBy) =>
        BucketListItem(id: 'b', title: 'Kyoto', order: 0, createdBy: createdBy);

    test("is true only for the partner's item", () {
      expect(item(_partner).isPartners(_me), isTrue);
      expect(item(_me).isPartners(_me), isFalse);
    });

    test('an item with no recorded author is open to both', () {
      expect(item(null).isPartners(_me), isFalse);
      expect(item(_partner).isPartners(null), isFalse);
    });

    test('a note keeps its author through JSON and copyWith', () {
      final note = CommentData(
        authorName: 'Sam',
        content: 'Hi',
        date: DateTime(2026, 12, 5),
        authorId: _partner,
      );
      final back = CommentData.fromJson(note.toJson()).copyWith(isPinned: true);
      expect(back.authorId, _partner);
      expect(back.isPinned, isTrue);
      expect(back.isPartners(_me), isTrue);
    });

    test('a legacy note without an author omits the key', () {
      final note = CommentData(
        authorName: 'Sam',
        content: 'Hi',
        date: DateTime(2026, 12, 5),
      );
      expect(note.toJson().containsKey('authorId'), isFalse);
      expect(note.toJson()['content'], 'Hi');
    });
  });
}
