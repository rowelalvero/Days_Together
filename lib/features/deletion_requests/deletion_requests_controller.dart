import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:days_together/core/constants/tables.dart';
import 'package:days_together/core/notifications/notification_service.dart';
import 'package:days_together/core/riverpod/supabase_lifecycle_notifier.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';
import 'package:days_together/features/deletion_requests/domain/entities/deletion_request.dart';

/// Deletion requests: inside a couple, an item's author deletes it directly;
/// the partner can only ask (invariant S19). This controller sends those
/// requests, lists the couple's requests, and answers or withdraws them.
///
/// The server decides everything -- `request_deletion` refuses items that
/// aren't the partner's, `resolve_deletion_request` lets only the author
/// answer -- so this holds no cache: the list is small and always fetched.
class DeletionRequestsController extends Notifier<DeletionRequestsState>
    with SupabaseLifecycleNotifier<DeletionRequestsState> {
  @override
  String get tableName => Tables.deletionRequests;

  @override
  DeletionRequestsState build() {
    initSessionLifecycle();
    return const DeletionRequestsState();
  }

  @override
  Future<void> purgeCache() async {
    state = const DeletionRequestsState(isLoading: false);
  }

  @override
  Future<void> syncInitialData() async {
    if (coupleId == null) return;
    final generation = sessionGeneration;
    try {
      final List<dynamic> rows = await Supabase.instance.client
          .from(Tables.deletionRequests)
          .select()
          .eq('couple_id', coupleId!)
          .order('created_at', ascending: false);
      if (isStale(generation)) return;
      state = state.copyWith(requests: _parse(rows), isLoading: false);
    } catch (e) {
      debugPrint('DeletionRequestsController.syncInitialData error: $e');
      if (isStale(generation)) return;
      state = state.copyWith(isLoading: false);
    }
  }

  @override
  void onRealtimeData(List<Map<String, dynamic>> dataList) {
    if (!ref.mounted) return;
    state = state.copyWith(requests: _parse(dataList), isLoading: false);
  }

  List<DeletionRequest> _parse(List<dynamic> rows) => [
    for (final row in rows)
      ?DeletionRequest.fromRow(Map<String, dynamic>.from(row as Map)),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Asks the partner to delete their item [targetId].
  Future<DeletionRequestResult> request(
    DeletableKind kind,
    String targetId,
  ) async {
    if (coupleId == null) return DeletionRequestResult.failed;
    try {
      final result = Map<String, dynamic>.from(
        await Supabase.instance.client.rpc(
              'request_deletion',
              params: {'p_table': kind.table, 'p_id': targetId},
            )
            as Map,
      );
      if (result['success'] != true) {
        return result['error_code'] == 'delete_directly'
            ? DeletionRequestResult.deleteDirectly
            : DeletionRequestResult.failed;
      }
      if (result['already_pending'] == true) {
        return DeletionRequestResult.alreadyPending;
      }
      await syncInitialData();
      // Generic on purpose: no item title on the lock screen.
      unawaited(
        NotificationService()
            .sendPartnerNotification(
              title: 'Deletion request',
              body: 'Your partner asked to delete one of your ${kind.noun}s',
              feature: 'deletion_requests',
            )
            .catchError((Object e) {
              debugPrint('DeletionRequestsController push failed: $e');
            }),
      );
      return DeletionRequestResult.requested;
    } catch (e) {
      debugPrint('DeletionRequestsController.request error: $e');
      return DeletionRequestResult.failed;
    }
  }

  /// Approves (deletes the item) or declines [request]. Only its author can.
  Future<bool> answer(DeletionRequest request, {required bool approve}) async {
    try {
      final result = Map<String, dynamic>.from(
        await Supabase.instance.client.rpc(
              'resolve_deletion_request',
              params: {'p_request_id': request.id, 'p_approve': approve},
            )
            as Map,
      );
      if (result['success'] != true) return false;
      await syncInitialData();
      unawaited(
        NotificationService()
            .sendPartnerNotification(
              title: approve ? 'Request approved' : 'Request declined',
              body: approve
                  ? 'Your partner deleted the ${request.kind.noun} you asked about'
                  : 'Your partner kept the ${request.kind.noun} you asked about',
              feature: 'deletion_requests',
            )
            .catchError((Object e) {
              debugPrint('DeletionRequestsController push failed: $e');
            }),
      );
      return true;
    } catch (e) {
      debugPrint('DeletionRequestsController.answer error: $e');
      return false;
    }
  }

  /// Withdraws the caller's pending [request], or dismisses a declined one.
  Future<bool> withdraw(DeletionRequest request) async {
    final before = state.requests;
    state = state.copyWith(
      requests: [
        for (final r in before)
          if (r.id != request.id) r,
      ],
    );
    try {
      await Supabase.instance.client
          .from(Tables.deletionRequests)
          .delete()
          .eq('id', request.id);
      return true;
    } catch (e) {
      debugPrint('DeletionRequestsController.withdraw error: $e');
      if (ref.mounted) state = state.copyWith(requests: before);
      return false;
    }
  }
}

final deletionRequestsControllerProvider =
    NotifierProvider.autoDispose<
      DeletionRequestsController,
      DeletionRequestsState
    >(DeletionRequestsController.new, dependencies: [coupleSessionProvider]);
