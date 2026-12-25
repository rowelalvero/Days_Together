// The phone's half of phone.spec.ts: its own code, signed in as one partner,
// while the other has the website open. Run by that test, never by itself.

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:days_together/core/network/row_change.dart';
import 'package:days_together/core/network/supabase_sync_service.dart';
import 'package:days_together/core/security/couple_key_backup.dart';
import 'package:days_together/core/security/photo_encryption_service.dart';
import 'package:days_together/core/session/partner_presence.dart';
import 'package:days_together/features/chat/love_chat_controller.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';
import 'package:days_together/features/deletion_requests/domain/entities/deletion_request.dart';
import 'package:days_together/features/timeline/timeline_controller.dart';
import 'package:days_together/shared/models/timeline_model.dart';

final _env = Platform.environment;

/// One pixel.
final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  test('the phone and the open website share everything', () async {
    final coupleId = _env['PHONE_COUPLE']!;
    final partnerId = _env['PHONE_PARTNER']!;
    final client = SupabaseClient(
      _env['E2E_SUPABASE_URL']!,
      _env['E2E_SUPABASE_ANON_KEY']!,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    final session = await client.auth.signInWithPassword(
      email: _env['PHONE_EMAIL']!,
      password: _env['PHONE_PASSWORD']!,
    );
    client.realtime.setAuth(session.session!.accessToken);
    final me = session.user!.id;

    final changes = <String, List<RowChange>>{};
    final live = <String>{};
    const tables = ['love_notes', 'timeline_items', 'deletion_requests'];
    for (final table in tables) {
      SupabaseSyncService.instance.subscribeToCoupleRowChanges(
        // For tests, which the analyzer expects under test/.
        // ignore: invalid_use_of_visible_for_testing_member
        client: client,
        tableName: table,
        coupleId: coupleId,
        onChange: (change) => (changes[table] ??= []).add(change),
        onSubscribed: () => live.add(table),
        onError: (e) => fail('$table: $e'),
        onClosed: () {},
      );
    }
    final present = <String>{};
    final presence = client.channel(
      presenceTopicFor(coupleId),
      opts: const RealtimeChannelConfig(private: true),
    );
    presence
        .onPresenceSync((_) {
          present
            ..clear()
            ..addAll([
              for (final state in presence.presenceState())
                for (final p in state.presences) p.payload['user_id'] as String,
            ]);
        })
        .subscribe((status, [_]) async {
          if (status != RealtimeSubscribeStatus.subscribed) return;
          await presence.track({
            'user_id': me,
            'online_at': DateTime.now().toIso8601String(),
          });
        });

    Future<T> until<T>(String what, T? Function() find) async {
      for (var i = 0; i < 600; i++) {
        final found = find();
        if (found != null) return found;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      fail('waited a minute for: $what');
    }

    Map<String, dynamic>? row(String table, String field, Object value) =>
        changes[table]
            ?.where((c) => c.newRecord[field] == value)
            .firstOrNull
            ?.newRecord;

    await until('live feeds', () => live.length == tables.length ? true : null);

    // A photo key and its backup, then a memory with a photo.
    final random = Random.secure();
    final key = Uint8List.fromList(
      List.generate(32, (_) => random.nextInt(256)),
    );
    final renewed = await client.rpc('regenerate_recovery_code') as Map;
    final code = renewed['recovery_code'] as String;
    final backup = await CoupleKeyBackup.seal(
      coupleKey: key,
      recoveryCode: code,
      coupleId: coupleId,
    );
    final stored = await client.rpc(
      'store_couple_key_backup',
      params: {
        'p_lookup_key': CoupleKeyBackup.lookupKeyOf(code),
        'p_backup': backup,
      },
    );
    expect(stored, isTrue);
    final photos = client.storage.from('timeline');
    final path = 'couples/$coupleId/timeline/m_1_0.jpg';
    await photos.uploadBinary(
      path,
      await PhotoEncryptionService.instance.encryptBytes(_picture, key),
      fileOptions: const FileOptions(contentType: 'application/octet-stream'),
    );
    final memory = TimelineItemData(
      title: 'From the phone',
      description: '',
      date: DateTime.now(),
      isImageCard: true,
      position: 0,
      photoUrls: [path],
      comments: [
        CommentData(
          authorName: 'Ben',
          content: 'Taken on the pier',
          date: DateTime.now(),
        ),
      ],
    );
    await client.from('timeline_items').upsert({
      'id': memory.id,
      'couple_id': coupleId,
      'title': memory.title,
      'description': memory.description,
      'network_image_url': path,
      'date': memory.date.toUtc().toIso8601String(),
      'is_image_card': memory.isImageCard,
      'position': memory.position,
      'mood': memory.mood,
      'photo_urls': memory.photoUrls,
      'is_pinned': memory.isPinned,
      'comments': [for (final c in memory.comments) c.toJson()],
    });
    // The website's test reads this line.
    // ignore: avoid_print
    print('PHONE ${jsonEncode({'code': code})}');

    // The website is open: greet it, and wait for its answer.
    await until(
      'the partner online',
      () => present.contains(partnerId) ? true : null,
    );
    await client.from('love_notes').upsert({
      'couple_id': coupleId,
      'type': 'chat',
      'content': 'Phone here ❤️',
      'sender_id': me,
    });
    await until(
      'the web message, live',
      () => row('love_notes', 'content', 'Web here ❤️'),
    );
    final chat = await LoveChatController.queryPage(
      client,
      coupleId: coupleId,
      limit: 50,
    );
    expect(chat.map((m) => (m['content'], m['sender_id'])), [
      ('Web here ❤️', partnerId),
      ('Phone here ❤️', me),
    ]);

    // Its memory: found in the phone's list, its photo opened, its note read.
    await until(
      'the web memory, live',
      () => row('timeline_items', 'title', 'From the web'),
    );
    final listed = await TimelineController.queryPage(
      client,
      coupleId: coupleId,
      ascending: false,
      limit: 10,
    );
    final theirs = listed.singleWhere((m) => m['title'] == 'From the web');
    expect(theirs['created_by'], partnerId);
    final photo = await PhotoEncryptionService.instance.decryptBytes(
      await photos.download((theirs['photo_urls'] as List).single as String),
      key,
    );
    expect(photo.sublist(0, 3), [0xff, 0xd8, 0xff], reason: 'a JPEG');
    final notes = await until('the web note on the phone memory', () {
      final latest = changes['timeline_items']
          ?.where((c) => c.id == memory.id)
          .lastOrNull
          ?.newRecord['comments'];
      return latest is List && latest.length == 2 ? latest : null;
    });
    final note = CommentData.fromJson(
      Map<String, dynamic>.from(notes.last as Map),
    );
    expect((note.content, note.authorId), ('Lovely light', partnerId));

    // It asks to delete the phone's memory, and the phone agrees.
    final request = DeletionRequest.fromRow(
      await until(
        'the deletion request, live',
        () => row('deletion_requests', 'target_id', memory.id),
      ),
    )!;
    expect(request.kind, DeletableKind.memory);
    expect(
      (request.requestedBy, request.authorId, request.isDeclined),
      (partnerId, me, false),
    );
    final resolved = await client.rpc(
      'resolve_deletion_request',
      params: {'p_request_id': request.id, 'p_approve': true},
    );
    expect((resolved as Map)['success'], isTrue);

    await until(
      'the partner gone',
      () => present.contains(partnerId) ? null : true,
    );
    await client.removeAllChannels();
    await client.dispose();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
