// The chat outbox (audit F-07): a message that doesn't reach the server is
// marked "not sent", kept (in memory and in the cache), retried after each
// re-sync or on tap, and sent at most once. A delete that doesn't reach the
// server puts the message back. The server is faked by overriding the
// controller's fetchPage / sendRow / deleteRow seams.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/constants/prefs_keys.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/chat/presentation/widgets/chat_bubble.dart';
import 'package:days_together/shared/models/app_settings.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/core/storage/scoped_json_cache.dart';
import 'package:days_together/features/chat/domain/entities/love_chat_model.dart';
import 'package:days_together/features/chat/love_chat_controller.dart';
import 'package:days_together/features/chat/love_chat_state.dart';

const _userId = 'outbox-user';
const _coupleId = 'outbox-couple';

class _Session extends CoupleSession {
  @override
  String? get userId => _userId;
  @override
  String? get coupleId => _coupleId;
  @override
  bool get isSupabaseAvailable => false;
}

/// An in-memory love_notes table that can go offline.
class _FakeServerChat extends LoveChatController {
  final Map<String, Map<String, dynamic>> rows = {};
  bool online = true;
  int writes = 0;
  int pushes = 0;

  @override
  Future<List<Map<String, dynamic>>> fetchPage({
    ChatCursor? before,
    required int limit,
  }) async {
    if (!online) throw Exception('offline');
    final all = rows.values.toList()
      ..sort(
        (a, b) =>
            (b['created_at'] as String).compareTo(a['created_at'] as String),
      );
    return all.take(limit).toList();
  }

  /// What the server's clock says (audit F-13): it, not the phone, sets
  /// created_at, and a repeat keeps the first.
  DateTime serverNow = DateTime.utc(2026, 12, 6, 12);

  @override
  Future<Map<String, dynamic>> sendRow(Map<String, dynamic> row) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (!online) throw Exception('offline');
    writes++;
    final id = row['id'] as String;
    final stored = {
      ...row,
      'created_at': rows[id]?['created_at'] ?? serverNow.toIso8601String(),
    };
    serverNow = serverNow.add(const Duration(seconds: 1));
    rows[id] = stored; // an upsert: repeats change nothing
    return stored;
  }

  @override
  Future<void> deleteRow(String id) async {
    if (!online) throw Exception('offline');
    rows.remove(id);
  }

  @override
  Future<void> notifyPartner() async => pushes++;
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  late _FakeServerChat server;
  late ProviderContainer container;

  LoveChatState state() => container.read(loveChatControllerProvider);
  LoveChatMessage mine(String content) =>
      state().messages.firstWhere((m) => m.content == content);

  Future<void> start({Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues({
      PrefsKeys.userId: _userId,
      ...prefs,
    });
    container = ProviderContainer(
      overrides: [
        coupleSessionProvider.overrideWithValue(_Session()),
        loveChatControllerProvider.overrideWith(() => server),
      ],
    );
    addTearDown(container.dispose);
    container.listen(loveChatControllerProvider, (_, _) {});
    await _settle();
  }

  setUp(() => server = _FakeServerChat());

  test('a sent message is marked sent and the partner is told', () async {
    await start();
    await server.sendMessage('hello', 'Me');

    expect(mine('hello').status, ChatSendStatus.sent);
    expect(server.rows, hasLength(1));
    expect(server.pushes, 1);
  });

  test('it shows as sending until the server has it', () async {
    await start();
    final send = server.sendMessage('on its way', 'Me');
    await Future<void>.delayed(Duration.zero);
    expect(mine('on its way').status, ChatSendStatus.sending);
    await send;
    expect(mine('on its way').status, ChatSendStatus.sent);
  });

  test('offline, a message is marked not sent, kept, and the caller is '
      'told', () async {
    await start();
    server.online = false;

    await expectLater(server.sendMessage('miss you', 'Me'), throwsException);

    expect(mine('miss you').status, ChatSendStatus.failed);
    expect(server.rows, isEmpty);
    expect(server.pushes, 0);
  });

  test('a reconnect sends the outbox in order, each once', () async {
    await start();
    server.online = false;
    for (final text in ['one', 'two', 'three']) {
      await expectLater(server.sendMessage(text, 'Me'), throwsException);
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }

    server.online = true;
    await server.syncInitialData(); // what a reconnect runs

    expect(server.rows.values.map((r) => r['content']), [
      'one',
      'two',
      'three',
    ]);
    expect(server.writes, 3);
    expect(server.pushes, 3);
    for (final text in ['one', 'two', 'three']) {
      expect(mine(text).status, ChatSendStatus.sent);
    }

    await server.syncInitialData(); // nothing left to send
    expect(server.writes, 3);
  });

  test('a re-sync that fails keeps the outbox', () async {
    await start();
    server.online = false;
    await expectLater(server.sendMessage('still here', 'Me'), throwsException);

    await server.syncInitialData();
    expect(mine('still here').status, ChatSendStatus.failed);
  });

  test('tapping retry sends it; while offline it stays not sent', () async {
    await start();
    server.online = false;
    await expectLater(server.sendMessage('retry me', 'Me'), throwsException);
    final id = mine('retry me').id;

    await expectLater(server.retryMessage(id), throwsException);
    expect(mine('retry me').status, ChatSendStatus.failed);

    server.online = true;
    await server.retryMessage(id);
    expect(mine('retry me').status, ChatSendStatus.sent);
    expect(server.rows.keys, [id]);
  });

  test('a retry and a re-sync at once send the message once', () async {
    await start();
    server.online = false;
    await expectLater(server.sendMessage('once', 'Me'), throwsException);
    server.online = true;

    await Future.wait([
      server.retryMessage(mine('once').id),
      server.syncInitialData(),
    ]);
    expect(server.writes, 1);
  });

  test('the outbox survives a restart and is sent on launch', () async {
    final key = ScopedJsonCache('love_chat_messages').keyFor(_userId);
    final cached = LoveChatMessage(
      senderId: 'you',
      senderName: 'Me',
      content: 'written before the app closed',
      status: ChatSendStatus.sending, // closed mid-send
    );
    final sentEarlier = LoveChatMessage(
      senderId: 'you',
      senderName: 'Me',
      content: 'already delivered',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
    );
    server.rows[sentEarlier.id] = {
      'id': sentEarlier.id,
      'type': 'chat',
      'content': sentEarlier.content,
      'sender_id': _userId,
      'created_at': sentEarlier.createdAt.toUtc().toIso8601String(),
    };

    await start(
      prefs: {
        key: jsonEncode([cached.toJson(), sentEarlier.toJson()]),
      },
    );

    expect(server.rows.keys, containsAll([cached.id, sentEarlier.id]));
    expect(server.writes, 1); // only the unsent one
    expect(mine('written before the app closed').status, ChatSendStatus.sent);
  });

  test('a cached message that was mid-send reads back as not sent', () {
    final json = LoveChatMessage(
      senderId: 'you',
      senderName: 'Me',
      content: 'x',
      status: ChatSendStatus.sending,
    ).toJson();
    expect(LoveChatMessage.fromJson(json).status, ChatSendStatus.failed);
    // Older caches have no status: those messages were sent.
    expect(
      LoveChatMessage.fromJson(json..remove('status')).status,
      ChatSendStatus.sent,
    );
  });

  test('a delete that fails puts the message back and says so', () async {
    await start();
    await server.sendMessage('keep me', 'Me');
    final id = mine('keep me').id;
    server.online = false;

    await expectLater(server.deleteMessage(id), throwsException);

    expect(state().messages.map((m) => m.id), contains(id));
    expect(server.rows.keys, contains(id));
  });

  test('a delete that works removes it on both sides', () async {
    await start();
    await server.sendMessage('remove me', 'Me');
    final id = mine('remove me').id;

    await server.deleteMessage(id);

    expect(state().messages.map((m) => m.id), isNot(contains(id)));
    expect(server.rows, isEmpty);
  });

  test('deleting a message that never got there needs no server', () async {
    await start();
    server.online = false;
    await expectLater(server.sendMessage('never mind', 'Me'), throwsException);
    final id = mine('never mind').id;

    await server.deleteMessage(id);

    expect(state().messages.map((m) => m.id), isNot(contains(id)));
    server.online = true;
    await server.syncInitialData();
    expect(server.rows, isEmpty); // not resurrected by the outbox
  });

  group('ChatBubble', () {
    Future<void> pump(
      WidgetTester tester,
      ChatSendStatus status, {
      bool isMe = true,
      VoidCallback? onRetry,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatBubble(
            message: LoveChatMessage(
              senderId: isMe ? 'you' : 'partner',
              senderName: 'Me',
              content: 'hello',
              status: status,
            ),
            isMe: isMe,
            isFirstInGroup: true,
            isLastInGroup: true,
            theme: ThemeManager.themes[ThemeType.midnightRose]!,
            isRevealed: false,
            visibleNotes: const [],
            onToggleReveal: () {},
            onRetry: onRetry,
          ),
        ),
      ),
    );

    testWidgets('says when a message is on its way', (tester) async {
      await pump(tester, ChatSendStatus.sending);
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('Sending…'), findsOneWidget);
    });

    testWidgets('a message that did not arrive offers a retry', (tester) async {
      var retried = 0;
      await pump(tester, ChatSendStatus.failed, onRetry: () => retried++);
      await tester.tap(find.text('Not sent · Tap to retry'));
      expect(retried, 1);
    });

    testWidgets('a sent message shows no status', (tester) async {
      await pump(tester, ChatSendStatus.sent);
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('Sending…'), findsNothing);
      expect(find.textContaining('Not sent'), findsNothing);
    });
  });

  test("a sent message takes the server's time, not the phone's", () async {
    await start();
    // This phone's clock is a day ahead.
    await server.sendMessage('clock is wrong', 'Me');
    expect(
      mine('clock is wrong').createdAt.toUtc(),
      DateTime.utc(2026, 12, 6, 12),
    );
    expect(server.rows.values.single.containsKey('created_at'), isTrue);
  });

  test("the server's times decide the order", () async {
    await start();
    server.online = false;
    // Written first, but it only reaches the server after the next one.
    await expectLater(
      server.sendMessage('written first', 'Me'),
      throwsException,
    );
    server.online = true;
    await server.sendMessage('written second', 'Me');
    await server.syncInitialData(); // the outbox sends 'written first' now

    expect(state().messages.map((m) => m.content).take(2), [
      'written first',
      'written second',
    ]);
  });
}
