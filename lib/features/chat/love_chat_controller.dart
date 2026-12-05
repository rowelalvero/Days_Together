import 'dart:convert';
import 'package:days_together/core/notifications/partner_notice.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:days_together/core/models/paging_status.dart';
import 'package:days_together/core/notifications/notification_service.dart';
import 'package:days_together/core/network/row_change.dart';
import 'package:days_together/core/riverpod/supabase_lifecycle_notifier.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/features/chat/love_chat_state.dart';
import 'package:days_together/features/chat/domain/entities/love_chat_model.dart';
import 'package:days_together/core/constants/tables.dart';
import 'package:days_together/core/storage/scoped_json_cache.dart';

/// Riverpod port of `LoveChatProvider` (Phase 6a of the architecture
/// migration, ported together with `NoteitController` since both read the
/// `love_notes` table).
///
/// **The `love_notes` "collision" ADR-005/ADR-013 planned to fix by giving
/// each feature a distinct, server-side-`type`-filtered subscription key is
/// NOT implemented that way here -- it turns out to be technically
/// infeasible with the installed `supabase` package (2.13.0), not merely
/// deprioritized.** `SupabaseStreamBuilder` (the type `.stream()` returns)
/// stores its `.eq()` filter in a single nullable field,
/// `_StreamPostgrestFilter? _streamFilter` (`supabase_stream_builder.dart`,
/// verified directly against the installed package source) -- calling
/// `.eq()` twice does not combine two filters, it silently **overwrites**
/// the first. Chaining `.eq('couple_id', coupleId).eq('type', 'chat')` as
/// ADR-005 prescribed would drop the `couple_id` scoping entirely, a much
/// worse bug than the one it was meant to fix (every couple's chat rows,
/// not just this couple's). The same single-filter limit applies to the
/// lower-level `channel().onPostgresChanges(filter: PostgresChangeFilter)`
/// API this wraps, so bypassing `.stream()` doesn't route around it either
/// -- a true server-side compound filter would need a schema change (e.g.
/// a Postgres view per type), which is out of scope for an
/// application-layer migration phase and was explicitly ruled out for this
/// migration regardless (ADR-013: "the `love_notes` table's schema is not
/// touched by this migration").
///
/// So both `NoteitController` and `LoveChatController` keep `tableName =>
/// 'love_notes'`, deliberately sharing `SupabaseLifecycleNotifier`'s
/// default subscription key (`'love_notes_$coupleId'`) exactly as the
/// original `NoteitProvider`/`LoveChatProvider` did, each still filtering
/// client-side in `onRealtimeData`. This was never actually a bug: the
/// shared key is `RealtimeSubscriptionManager`'s deduplication doing
/// exactly its job (one physical subscription, two logical consumers) --
/// see this unit's roadmap entry for the corrections made to ADR-005 and
/// ADR-013 to stop describing it as one.

/// Orders messages newest-first, breaking ties on the list's existing order.
///
/// `List.sort` is documented as **not** stable, and `DateTime.now()` routinely
/// repeats within the same millisecond for messages created in quick
/// succession. A plain `sort((a, b) => b.createdAt.compareTo(a.createdAt))`
/// therefore left same-millisecond messages in an arbitrary order: a
/// just-prepended message could be pushed out of position 0, and at the
/// [LoveChatController.maxLocalMessages] boundary it could be truncated away
/// entirely. Decorating each element with its original index makes the
/// ordering total, so ties keep the order they arrived in and the result is
/// deterministic.
///
/// This was previously visible only as an intermittent test failure
/// (`love_chat_controller_test.dart`'s maxLocalMessages cap, ~1 run in 3), but
/// the same tie affects real sends: two messages posted in the same
/// millisecond could display in either order.
List<LoveChatMessage> _sortedNewestFirst(Iterable<LoveChatMessage> messages) {
  final indexed = messages.toList().indexed.toList();
  indexed.sort((a, b) {
    final byRecency = b.$2.createdAt.compareTo(a.$2.createdAt);
    return byRecency != 0 ? byRecency : a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

/// Paged: when paired, the newest [maxLocalMessages] load first and older
/// history loads [olderPageSize] at a time as the user scrolls up
/// ([loadOlder]). The on-disk cache (and the unpaired, local-only list) keep
/// only the newest [maxLocalMessages].
class LoveChatController extends Notifier<LoveChatState>
    with SupabaseLifecycleNotifier<LoveChatState> {
  static const ScopedJsonCache _cache = ScopedJsonCache('love_chat_messages');
  static const int maxLocalMessages = 100;
  static const int olderPageSize = 50;
  static const int _maxResyncWindow = 500;

  /// Keyset position (created_at, id) of the oldest message paged in from
  /// the server; live inserts don't move it.
  ChatCursor? _cursor;
  int _pagedCount = 0;
  bool _loadingOlder = false;
  Future<void> _localLoad = Future.value();

  @override
  String get tableName => Tables.loveNotes;

  @override
  LoveChatState build() {
    // Per ADR-005: chat and scrapbook are exempted from autoDispose's
    // default teardown, since losing and re-establishing the realtime
    // subscription during a brief background/tab-switch would visibly drop
    // incoming messages during the gap.
    ref.keepAlive();
    // The sync waits for the cache, so the (older) cache can never land on
    // top of the fresh page.
    _localLoad = _loadFromCache();
    initSessionLifecycle();
    return const LoveChatState();
  }

  Future<void> _loadFromCache() async {
    try {
      final jsonString = await _cache.read();
      if (jsonString != null) {
        final jsonList = jsonDecode(jsonString) as List;
        final List<LoveChatMessage> parsedList = [];
        for (final item in jsonList) {
          try {
            if (item is Map<String, dynamic>) {
              parsedList.add(LoveChatMessage.fromJson(item));
            } else if (item is Map) {
              parsedList.add(
                LoveChatMessage.fromJson(Map<String, dynamic>.from(item)),
              );
            }
          } catch (itemErr) {
            debugPrint(
              'LoveChatController: skipping malformed chat item: $itemErr',
            );
          }
        }

        final sortedList = _sortedNewestFirst(parsedList);
        final bool hadExcess = sortedList.length > maxLocalMessages;
        final bounded = sortedList.take(maxLocalMessages).toList();

        if (!ref.mounted) return;
        state = state.copyWith(messages: bounded, isLoading: false);
        // Migrate/trim oversized legacy SharedPreferences cache on disk.
        if (hadExcess) await _persistLocalOnly();
      } else {
        final welcome = _welcomeMessage();
        if (!ref.mounted) return;
        state = state.copyWith(messages: welcome, isLoading: false);
        await _persistLocalOnly();
      }
    } catch (e, st) {
      debugPrint('LoveChatController._loadFromCache failed: $e\n$st');
      if (!ref.mounted) return;
      state = state.copyWith(messages: [], isLoading: false);
    }
  }

  List<LoveChatMessage> _welcomeMessage() {
    return [
      LoveChatMessage(
        senderId: 'partner',
        senderName: 'Partner',
        content:
            'Hi honey! Welcome to our private Love Chat! 💬 Type a message to chat with me.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
      ),
    ];
  }

  /// Unpaired, the list is local-only and capped. Paired, nothing is
  /// dropped from memory: older pages the user scrolled in stay, and the
  /// cache is bounded separately (see [_persistLocalOnly]).
  List<LoveChatMessage> _bounded(List<LoveChatMessage> newestFirst) =>
      coupleId == null
      ? newestFirst.take(maxLocalMessages).toList()
      : newestFirst;

  @override
  Future<void> purgeCache() async {
    _cursor = null;
    _pagedCount = 0;
    state = state.copyWith(
      messages: [],
      isLoading: false,
      paging: const PagingStatus(),
    );
    await _cache.clearAll();
  }

  /// Chat messages newest first, strictly older than [before] in
  /// (created_at, id) order. Static so the e2e test runs this exact query
  /// against a real server.
  /// How many chat messages the couple sent in [from, to) -- counted on the
  /// server, so it doesn't depend on how much history is paged in.
  static Future<int> queryCountInRange(
    SupabaseClient client, {
    required String coupleId,
    required DateTime from,
    required DateTime to,
  }) async {
    final res = await client
        .from(Tables.loveNotes)
        .select('id')
        .eq('couple_id', coupleId)
        .eq('type', 'chat')
        .gte('created_at', from.toUtc().toIso8601String())
        .lt('created_at', to.toUtc().toIso8601String())
        .limit(1)
        .count(CountOption.exact);
    return res.count;
  }

  /// [queryCountInRange] for this couple; 0 when unpaired.
  Future<int> countInRange(DateTime from, DateTime to) {
    final id = coupleId;
    if (id == null) return Future.value(0);
    return queryCountInRange(
      Supabase.instance.client,
      coupleId: id,
      from: from,
      to: to,
    );
  }

  static Future<List<Map<String, dynamic>>> queryPage(
    SupabaseClient client, {
    required String coupleId,
    ChatCursor? before,
    required int limit,
  }) async {
    var query = client
        .from(Tables.loveNotes)
        .select()
        .eq('couple_id', coupleId)
        .eq('type', 'chat');
    if (before != null) {
      final at = before.createdAt.toUtc().toIso8601String();
      query = query.or(
        'created_at.lt."$at",and(created_at.eq."$at",id.lt.${before.id})',
      );
    }
    return await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit);
  }

  /// Overridden in tests.
  @visibleForTesting
  Future<List<Map<String, dynamic>>> fetchPage({
    ChatCursor? before,
    required int limit,
  }) => queryPage(
    Supabase.instance.client,
    coupleId: coupleId!,
    before: before,
    limit: limit,
  );

  /// The server's own last row, not the client's sort: the client orders
  /// ties by arrival, the server by id.
  static ChatCursor? _cursorAfter(List<dynamic> rows) {
    if (rows.isEmpty) return null;
    final last = rows.last as Map<String, dynamic>;
    return (
      createdAt: DateTime.parse(last['created_at'] as String),
      id: last['id'] as String,
    );
  }

  /// Loads the next page of older messages; one request at a time, nothing
  /// once the beginning of the conversation is reached.
  Future<void> loadOlder() async {
    final cursor = _cursor;
    if (coupleId == null ||
        !state.paging.hasMore ||
        _loadingOlder ||
        cursor == null) {
      return;
    }
    _loadingOlder = true;
    final generation = sessionGeneration;
    state = state.copyWith(
      paging: state.paging.copyWith(isLoadingMore: true, loadMoreFailed: false),
    );
    try {
      final res = await fetchPage(before: cursor, limit: olderPageSize);
      if (isStale(generation)) return;
      _cursor = _cursorAfter(res) ?? cursor;
      _pagedCount += res.length;
      final known = {for (final m in state.messages) m.id};
      final older = res
          .map((data) => _parseMessage(data))
          .where((m) => !known.contains(m.id));
      state = state.copyWith(
        messages: _sortedNewestFirst([...state.messages, ...older]),
        paging: PagingStatus(hasMore: res.length == olderPageSize),
      );
    } catch (e) {
      debugPrint('LoveChatController.loadOlder error: $e');
      if (ref.mounted && !isStale(generation)) {
        state = state.copyWith(
          paging: state.paging.copyWith(loadMoreFailed: true),
        );
      }
    } finally {
      _loadingOlder = false;
      if (ref.mounted && state.paging.isLoadingMore) {
        state = state.copyWith(
          paging: state.paging.copyWith(isLoadingMore: false),
        );
      }
    }
  }

  /// The history footer's "Try again".
  Future<void> retryLoad() async {
    if (_cursor == null) {
      _pagedCount = 0;
      await syncInitialData();
      return;
    }
    await loadOlder();
  }

  @override
  Future<void> syncInitialData() async {
    if (coupleId == null) return;
    // Dropped if the user/couple changes while this is in flight
    // (audit F-15) -- see SupabaseLifecycleNotifier.isStale.
    final generation = sessionGeneration;
    await _localLoad;
    if (isStale(generation) || !ref.mounted) return;
    // A re-sync (reconnect) reloads the history already scrolled through.
    final limit = _pagedCount.clamp(maxLocalMessages, _maxResyncWindow);
    try {
      final res = await fetchPage(limit: limit);

      final parsed = _sortedNewestFirst(res.map((data) => _parseMessage(data)));

      if (isStale(generation)) return;
      _cursor = _cursorAfter(res);
      _pagedCount = res.length;
      // The server's page replaces the list, except the outbox: your
      // messages that haven't reached it yet stay, and are sent now.
      final onServer = {for (final m in parsed) m.id};
      final unsent = state.messages.where(
        (m) => m.isUnsent && !onServer.contains(m.id),
      );
      state = state.copyWith(
        messages: _sortedNewestFirst([...unsent, ...parsed]),
        isLoading: false,
        paging: PagingStatus(hasMore: res.length == limit),
      );
      await _persistLocalOnly();
      await _flushOutbox();
    } catch (e) {
      debugPrint('LoveChatController.syncInitialData error: $e');
      if (isStale(generation) || !ref.mounted) return;
      _cursor = null;
      state = state.copyWith(
        isLoading: false,
        paging: const PagingStatus(hasMore: true, loadMoreFailed: true),
      );
    }
  }

  LoveChatMessage _parseMessage(Map<String, dynamic> data) {
    final senderId = data['sender_id'] as String? ?? '';
    final senderType = (senderId == sessionUserId) ? 'you' : 'partner';
    return LoveChatMessage(
      id: data['id'] as String,
      senderId: senderType,
      senderName: (senderType == 'you') ? 'Me' : 'Partner',
      content: data['content'] as String? ?? '',
      createdAt: data['created_at'] != null
          ? DateTime.parse(data['created_at'] as String).toLocal()
          : DateTime.now(),
      isPinned: false,
    );
  }

  /// Row changes, not the full love_notes table (audit F-18): `.stream()`
  /// re-fetched every chat line AND every doodle's strokes on each launch and
  /// reconnect, then re-emitted the whole list per message.
  @override
  bool get usesRowChanges => true;

  @override
  void onRowChange(RowChange change) {
    if (!ref.mounted) return;
    final id = change.id;
    if (id == null) return;
    final others = state.messages.where((m) => m.id != id).toList();
    final isChat =
        change.type != RowChangeType.delete &&
        change.newRecord['type'] == 'chat';

    if (!isChat) {
      // A delete, or a row that is not (or no longer) a chat message.
      if (others.length == state.messages.length) return;
      state = state.copyWith(messages: others, isLoading: false);
    } else {
      state = state.copyWith(
        messages: _bounded(
          _sortedNewestFirst([_parseMessage(change.newRecord), ...others]),
        ),
        isLoading: false,
      );
    }
    _persistLocalOnly();
  }

  @override
  void onRealtimeError(Object error) {
    debugPrint('LoveChatController: Supabase sync error: $error');
    _loadFromCache();
  }

  /// Shows the message at once and sends it. Paired, it is marked
  /// [ChatSendStatus.sending] until the server has it, and
  /// [ChatSendStatus.failed] if it doesn't get there (audit F-07): then it
  /// stays in the outbox and this rethrows, so callers can say so.
  Future<void> sendMessage(String content, String senderName) async {
    final paired = coupleId != null && sessionUserId != null;
    final newMessage = LoveChatMessage(
      senderId: 'you',
      senderName: senderName,
      content: content,
      status: paired ? ChatSendStatus.sending : ChatSendStatus.sent,
    );

    final messages = _bounded(
      _sortedNewestFirst([newMessage, ...state.messages]),
    );
    state = state.copyWith(messages: messages);
    await _persist();

    if (paired) await _deliver(newMessage);
  }

  /// Sends a message that didn't arrive again; rethrows if it still can't.
  Future<void> retryMessage(String messageId) async {
    final message = state.messages
        .where((m) => m.id == messageId && m.senderId == 'you' && m.isUnsent)
        .firstOrNull;
    if (message == null || coupleId == null) return;
    await _deliver(message);
  }

  /// Ids being sent right now, so a retry and the outbox flush never send
  /// one message twice at once.
  final Set<String> _delivering = {};

  /// Writes [message] to the server. Safe to repeat: the row's id is the
  /// message's own, so a retry after a lost response changes nothing.
  Future<void> _deliver(LoveChatMessage message) async {
    if (!_delivering.add(message.id)) return;
    _setStatus(message.id, ChatSendStatus.sending);
    DateTime? serverTime;
    try {
      // No created_at: the server stamps its own clock's time (audit F-13),
      // so a phone with a wrong clock can't misplace the message.
      final stored = await sendRow({
        'id': message.id,
        'couple_id': coupleId,
        'type': 'chat',
        'content': message.content,
        'sender_id': sessionUserId,
      });
      final at = stored['created_at'];
      if (at is String) serverTime = DateTime.parse(at).toLocal();
    } catch (e) {
      debugPrint('LoveChatController: message not sent: $e');
      _setStatus(message.id, ChatSendStatus.failed);
      await _persist();
      rethrow;
    } finally {
      _delivering.remove(message.id);
    }
    _setStatus(message.id, ChatSendStatus.sent, createdAt: serverTime);
    await _persist();
    // The body carries no message text (audit F-09); a failed push is
    // non-fatal and is swallowed inside sendPartnerNotification.
    await notifyPartner();
  }

  /// Sends every message still in the outbox, oldest first, stopping at
  /// the first that fails (the rest would fail the same way, and order is
  /// kept). Runs after each (re)sync -- launch, pairing, reconnect.
  Future<void> _flushOutbox() async {
    final outbox =
        state.messages.where((m) => m.senderId == 'you' && m.isUnsent).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final message in outbox) {
      if (!ref.mounted || coupleId == null) return;
      try {
        await _deliver(message);
      } catch (_) {
        return;
      }
    }
  }

  /// Sets message [id]'s status, and the server's time once it has one
  /// (which can move the message in the order).
  void _setStatus(String id, ChatSendStatus status, {DateTime? createdAt}) {
    if (!ref.mounted) return;
    final updated = [
      for (final m in state.messages)
        m.id == id ? m.copyWith(status: status, createdAt: createdAt) : m,
    ];
    state = state.copyWith(
      messages: createdAt == null ? updated : _sortedNewestFirst(updated),
    );
  }

  /// The server write; returns the stored row (with the server's
  /// created_at). Overridden in tests.
  @visibleForTesting
  Future<Map<String, dynamic>> sendRow(Map<String, dynamic> row) => Supabase
      .instance
      .client
      .from(Tables.loveNotes)
      .upsert(row)
      .select()
      .single();

  /// The partner push, overridden in tests.
  @visibleForTesting
  Future<void> notifyPartner() =>
      NotificationService().sendPartnerNotification(PartnerNotice.chatMessage);

  /// The server delete, overridden in tests.
  @visibleForTesting
  Future<void> deleteRow(String id) =>
      Supabase.instance.client.from(Tables.loveNotes).delete().eq('id', id);

  /// Deletes one of your messages. If the server delete fails, the message
  /// comes back and this rethrows: it is not gone for your partner (audit
  /// F-07). A message that never reached the server is just dropped.
  Future<void> deleteMessage(String messageId) async {
    final message = state.messages.where((m) => m.id == messageId).firstOrNull;
    // Only its author deletes a message (the server refuses too, silently).
    if (message == null || message.senderId != 'you') return;
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != messageId).toList(),
    );
    await _persist();

    if (coupleId == null || message.isUnsent) return;
    try {
      await deleteRow(messageId);
    } catch (e) {
      debugPrint('LoveChatController.deleteMessage Supabase error: $e');
      if (ref.mounted && !state.messages.any((m) => m.id == messageId)) {
        state = state.copyWith(
          messages: _sortedNewestFirst([message, ...state.messages]),
        );
        await _persist();
      }
      rethrow;
    }
  }

  Future<void> _persist() => _persistLocalOnly();

  Future<void> _persistLocalOnly() async {
    try {
      final sorted = _sortedNewestFirst(state.messages);
      final bounded = sorted.take(maxLocalMessages).toList();
      // The outbox is never trimmed away.
      bounded.addAll(sorted.skip(maxLocalMessages).where((m) => m.isUnsent));
      final jsonList = bounded.map((m) => m.toJson()).toList();
      await _cache.write(jsonEncode(jsonList));
    } catch (e, st) {
      debugPrint('LoveChatController._persistLocalOnly failed: $e\n$st');
    }
  }
}

/// Keyset position in the chat's (created_at, id) newest-first order.
typedef ChatCursor = ({DateTime createdAt, String id});

final loveChatControllerProvider =
    NotifierProvider.autoDispose<LoveChatController, LoveChatState>(
      LoveChatController.new,
      dependencies: [coupleSessionProvider],
    );
