import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/calendar/calendar_controller.dart';
import 'package:days_together/features/chat/love_chat_controller.dart';
import 'package:days_together/features/love_studio/time_capsule_controller.dart';
import 'package:days_together/features/mood/daily_mood_controller.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/relationship/workspace_controller.dart';
import 'package:days_together/features/scrapbook/noteit_controller.dart';
import 'package:days_together/features/timeline/timeline_controller.dart';
import 'package:days_together/features/wrapped/data/wrapped_service.dart';
import 'package:days_together/features/wrapped/domain/wrapped_data.dart';

/// Wrapped's public surface: builds a year's summary from the features it
/// covers, so whatever opens Wrapped only shows progress and navigates.
///
/// Holds no state -- a summary is computed on demand and handed to the
/// Wrapped route, and archived years are read through [WrappedService].
class WrappedController {
  WrappedController(this._ref);

  final Ref _ref;

  /// Loads all of [year] and summarises it. Returns null when the year's
  /// memories or notes could not be loaded, rather than a summary that
  /// silently leaves them out.
  ///
  /// The timeline and scrapbook keep only a page in memory, so the year is
  /// loaded into them first (months already loaded are skipped); chat
  /// messages are only counted, server-side.
  Future<WrappedData?> buildYear(int year) async {
    final from = DateTime(year);
    final to = DateTime(year + 1);
    final (memories, notes, chatMessages) = await (
      _ref
          .read(timelineControllerProvider.notifier)
          .ensureRangeLoaded(from, to),
      _ref.read(noteitControllerProvider.notifier).ensureRangeLoaded(from, to),
      _ref.read(loveChatControllerProvider.notifier).countInRange(from, to),
    ).wait;
    if (!memories || !notes) return null;

    return WrappedService.aggregate(
      year: year,
      workspace: _ref.read(workspaceControllerProvider),
      profile: _ref.read(profileControllerProvider),
      tp: _ref.read(timelineControllerProvider),
      np: _ref.read(noteitControllerProvider),
      bp: _ref.read(bucketListControllerProvider),
      mp: _ref.read(dailyMoodControllerProvider),
      cp: _ref.read(calendarControllerProvider),
      cap: _ref.read(timeCapsuleControllerProvider),
      chatMessagesThisYear: chatMessages,
    );
  }
}

// Not autoDispose: buildYear awaits the loads, and an autoDispose provider
// read once (no listener) would be disposed under it mid-await.
final wrappedControllerProvider = Provider<WrappedController>(
  WrappedController.new,
  dependencies: [
    coupleSessionProvider,
    workspaceControllerProvider,
    profileControllerProvider,
    timelineControllerProvider,
    noteitControllerProvider,
    loveChatControllerProvider,
    bucketListControllerProvider,
    dailyMoodControllerProvider,
    calendarControllerProvider,
    timeCapsuleControllerProvider,
  ],
);
