// WrappedController.buildYear: loads the year into the paged timeline and
// scrapbook, counts chat messages, and summarises everything into
// WrappedData -- or returns null when the year couldn't be loaded, so the
// caller can say so instead of showing a summary with memories missing.
//
// Unpaired, the loaders return without touching Supabase; the timeline and
// chat are faked by subclassing to make a load fail or a count non-zero.

import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/calendar/calendar_controller.dart';
import 'package:days_together/features/chat/love_chat_controller.dart';
import 'package:days_together/features/love_studio/time_capsule_controller.dart';
import 'package:days_together/features/mood/daily_mood_controller.dart';
import 'package:days_together/features/scrapbook/noteit_controller.dart';
import 'package:days_together/features/timeline/timeline_controller.dart';
import 'package:days_together/features/wrapped/wrapped_controller.dart';

class _FailingTimeline extends TimelineController {
  final List<(DateTime, DateTime)> ranges = [];

  @override
  Future<bool> ensureRangeLoaded(DateTime from, DateTime to) async {
    ranges.add((from, to));
    return false;
  }
}

class _CountingChat extends LoveChatController {
  _CountingChat(this.count);

  final int count;
  final List<(DateTime, DateTime)> ranges = [];

  @override
  Future<int> countInRange(DateTime from, DateTime to) async {
    ranges.add((from, to));
    return count;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer start({
    TimelineController Function()? timeline,
    LoveChatController Function()? chat,
  }) {
    final container = ProviderContainer(
      overrides: [
        coupleSessionProvider.overrideWithValue(CoupleSession()),
        if (timeline != null) timelineControllerProvider.overrideWith(timeline),
        if (chat != null) loveChatControllerProvider.overrideWith(chat),
      ],
    );
    addTearDown(container.dispose);
    // In the app the shell's tabs keep these autoDispose controllers alive.
    container.listen(timelineControllerProvider, (_, _) {});
    container.listen(noteitControllerProvider, (_, _) {});
    container.listen(loveChatControllerProvider, (_, _) {});
    container.listen(bucketListControllerProvider, (_, _) {});
    container.listen(dailyMoodControllerProvider, (_, _) {});
    container.listen(calendarControllerProvider, (_, _) {});
    container.listen(timeCapsuleControllerProvider, (_, _) {});
    return container;
  }

  test('summarises the requested year', () async {
    final container = start();

    final data = await container
        .read(wrappedControllerProvider)
        .buildYear(2026);

    expect(data, isNotNull);
    expect(data!.year, 2026);
    expect(data.notesThisYear, 0);
  });

  test('counts the whole calendar year of chat as notes', () async {
    late _CountingChat chat;
    final container = start(chat: () => chat = _CountingChat(7));

    final data = await container
        .read(wrappedControllerProvider)
        .buildYear(2026);

    expect(chat.ranges, [(DateTime(2026), DateTime(2027))]);
    expect(data!.notesThisYear, 7);
  });

  test('returns null when the year cannot be loaded', () async {
    late _FailingTimeline timeline;
    final container = start(timeline: () => timeline = _FailingTimeline());

    final data = await container
        .read(wrappedControllerProvider)
        .buildYear(2026);

    expect(timeline.ranges, [(DateTime(2026), DateTime(2027))]);
    expect(data, isNull);
  });
}
