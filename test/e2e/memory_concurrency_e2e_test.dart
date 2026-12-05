// Concurrent edits to one memory, against a REAL Supabase stack (audit F-06).
//
// Two partners writing at once must not erase each other's work. Notes are
// appended by the server (`add_timeline_comment`), so simultaneous notes
// all survive. Content saves (`update_timeline_item`) carry the version
// they started from, so a stale copy is refused instead of overwriting a
// newer one. The pin is written on its own and is not part of the version,
// so the partner pinning never makes the author's edit look stale.
//
// Skipped unless pointed at a stack, like realtime_e2e_test.dart:
//   eval "$(supabase status -o env | grep -E '^(API_URL|ANON_KEY)=')"
//   E2E_SUPABASE_URL="$API_URL" E2E_SUPABASE_ANON_KEY="$ANON_KEY" \
//     flutter test test/e2e/memory_concurrency_e2e_test.dart
// Never run it against a hosted project: it signs up throwaway users.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _url = Platform.environment['E2E_SUPABASE_URL'];
final _anonKey = Platform.environment['E2E_SUPABASE_ANON_KEY'];
final _skip = (_url == null || _anonKey == null)
    ? 'set E2E_SUPABASE_URL and E2E_SUPABASE_ANON_KEY to run'
    : null;

class _User {
  _User(this.client, this.id);
  final SupabaseClient client;
  final String id;
}

Future<_User> _signUp(String tag) async {
  final client = SupabaseClient(
    _url!,
    _anonKey!,
    authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  final email = '$tag-${DateTime.now().microsecondsSinceEpoch}@e2e.local';
  final res = await client.auth.signUp(
    email: email,
    password: 'e2e-password-1',
  );
  return _User(client, res.user!.id);
}

Future<Map<String, dynamic>> _row(_User u, String id) =>
    u.client.from('timeline_items').select().eq('id', id).single();

/// Saves the memory's content as the app does, from [version].
Future<Map<String, dynamic>> _save(
  _User u,
  String id,
  int version,
  String title,
) async => Map<String, dynamic>.from(
  await u.client.rpc(
        'update_timeline_item',
        params: {
          'p_id': id,
          'p_expected_version': version,
          'p_title': title,
          'p_description': '',
          'p_location': null,
          'p_date': DateTime.utc(2026, 12, 6).toIso8601String(),
          'p_mood': '😍',
          'p_image_path': null,
          'p_network_image_url': null,
          'p_photo_urls': <String>[],
          'p_is_image_card': false,
        },
      )
      as Map,
);

void main() {
  late _User a;
  late _User b;
  late String coupleId;

  setUpAll(() async {
    if (_skip != null) return;
    a = await _signUp('mem-a');
    b = await _signUp('mem-b');
    final ws = await a.client.rpc('create_relationship_workspace');
    final joined = await b.client.rpc(
      'join_relationship_with_code',
      params: {'p_pairing_code': ws['pairing_code']},
    );
    expect(joined['success'], isTrue);
    coupleId = ws['couple_id'] as String;
  });

  tearDownAll(() async {
    if (_skip != null) return;
    for (final u in [a, b]) {
      await u.client.dispose();
    }
  });

  Future<String> newMemory(String title) async {
    final row = await a.client
        .from('timeline_items')
        .insert({
          'couple_id': coupleId,
          'title': title,
          'date': DateTime.utc(2026, 12, 6).toIso8601String(),
        })
        .select()
        .single();
    return row['id'] as String;
  }

  test('notes both partners write at the same moment all survive', () async {
    final id = await newMemory('Kyoto');
    Future<void> note(_User u, String text) => u.client.rpc(
      'add_timeline_comment',
      params: {
        'p_item_id': id,
        'p_comment': {
          'id': '${u.id}-$text',
          'authorName': 'x',
          'content': text,
          'date': DateTime.now().toUtc().toIso8601String(),
        },
      },
    );

    await Future.wait([
      for (var i = 0; i < 10; i++) ...[note(a, 'a$i'), note(b, 'b$i')],
    ]);

    final comments = (await _row(a, id))['comments'] as List;
    final texts = {for (final c in comments) (c as Map)['content']};
    expect(comments, hasLength(20));
    expect(texts, {
      for (var i = 0; i < 10; i++) ...['a$i', 'b$i'],
    });
    // Each is stamped with whoever really wrote it.
    final authors = {
      for (final c in comments) (c as Map)['content']: c['authorId'],
    };
    expect(authors['a3'], a.id);
    expect(authors['b7'], b.id);
  }, skip: _skip);

  test(
    'a save from a stale copy is refused, and the newer edit stays',
    () async {
      final id = await newMemory('First title');
      final v1 = ((await _row(a, id))['version'] as num).toInt();

      // Two devices both start from v1; the first save wins.
      final first = await _save(a, id, v1, 'From the phone');
      expect(first['success'], isTrue);
      expect(first['version'], v1 + 1);

      final stale = await _save(a, id, v1, 'From the tablet');
      expect(stale['success'], isFalse);
      expect(stale['error_code'], 'conflict');
      expect(stale['version'], v1 + 1);

      expect((await _row(b, id))['title'], 'From the phone');

      // Starting again from the current version works.
      final retry = await _save(a, id, v1 + 1, 'From the tablet');
      expect(retry['success'], isTrue);
      expect((await _row(b, id))['title'], 'From the tablet');
    },
    skip: _skip,
  );

  test(
    "the partner's pin neither blocks the author's edit nor is undone by it",
    () async {
      final id = await newMemory('Pin me');
      final v1 = ((await _row(a, id))['version'] as num).toInt();

      await b.client
          .from('timeline_items')
          .update({'is_pinned': true})
          .eq('id', id);
      expect(((await _row(a, id))['version'] as num).toInt(), v1);

      final saved = await _save(a, id, v1, 'Edited after the pin');
      expect(saved['success'], isTrue);

      final row = await _row(b, id);
      expect(row['title'], 'Edited after the pin');
      expect(row['is_pinned'], isTrue);
    },
    skip: _skip,
  );

  test("the partner cannot save over the author's content", () async {
    final id = await newMemory('Mine');
    final v1 = ((await _row(a, id))['version'] as num).toInt();
    await expectLater(
      _save(b, id, v1, 'Not yours'),
      throwsA(isA<PostgrestException>()),
    );
    expect((await _row(a, id))['title'], 'Mine');
  }, skip: _skip);
}
