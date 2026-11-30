@Tags(['a11y-sweep'])
library;

// Widget tests for TimelineTab, written before extracting its
// `_buildEmptyState` method into a real widget class -- these pin the
// screen's current rendered behavior so the extraction can be verified
// rather than assumed safe. The rest of the tab (list/storybook mode
// switching, scrub-index sync) is genuine interaction/state logic, not
// _buildX sprawl, so it stays on the tab's State.
//
// TimelineController and WorkspaceController are seeded through
// subclasses whose build() returns a fixed state (the same technique
// license_screen_test.dart uses). WorkspaceController.setStoryTitle
// delegates straight to CoupleSession, whose own Riverpod state isn't
// wired to rebuild in this isolated widget test, so that write is
// asserted against the shared CoupleSession instance directly (same
// pattern as settings_tab_test.dart).

import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:flutter_test/flutter_test.dart' as ft show testWidgets;
import 'dart:async' show Completer, runZonedGuarded;
import 'dart:convert' show jsonEncode;
import 'dart:io' show File, FileMode;
import 'package:shared_preferences/shared_preferences.dart'
    show SharedPreferences;
import 'package:days_together/shared/models/app_settings.dart'
    show AppSettings, ThemeType;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/features/relationship/workspace_controller.dart';
import 'package:days_together/features/relationship/workspace_state.dart';
import 'package:days_together/features/timeline/presentation/pages/timeline_tab.dart';
import 'package:days_together/features/timeline/presentation/widgets/add_item_dialog.dart';
import 'package:days_together/features/timeline/timeline_controller.dart';
import 'package:days_together/features/timeline/timeline_state.dart';
import 'package:days_together/shared/models/timeline_model.dart';

class _SeededTimeline extends TimelineController {
  _SeededTimeline(this._seed);
  final TimelineState _seed;
  @override
  TimelineState build() => _seed;
}

class _SeededWorkspace extends WorkspaceController {
  _SeededWorkspace(this._seed);
  final WorkspaceState _seed;
  @override
  WorkspaceState build() => _seed;
}

final _memoryOne = TimelineItemData(
  id: 'memory-1',
  title: 'Beach Day',
  description: 'We watched the sunset together.',
  date: DateTime(2024, 6, 15),
  isImageCard: false,
  position: 0,
  mood: '😍',
);

Future<void> _pump(
  WidgetTester tester, {
  required List<TimelineItemData> items,
  CoupleSession? session,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (session != null) coupleSessionProvider.overrideWithValue(session),
        timelineControllerProvider.overrideWith(
          () => _SeededTimeline(TimelineState(items: items, isLoading: false)),
        ),
        workspaceControllerProvider.overrideWith(
          () => _SeededWorkspace(const WorkspaceState(storyTitle: 'Our Story')),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: TimelineTab())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('TimelineTab', () {
    testWidgets(
      'shows the empty state and no FAB row when there are no items',
      (tester) async {
        await _pump(tester, items: []);

        expect(find.text('Your story begins here'), findsOneWidget);
        expect(find.text('Capture first memory'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);
        expect(find.byIcon(Icons.auto_stories_rounded), findsNothing);
      },
    );

    testWidgets('renders items and the sort/storybook FAB row', (tester) async {
      await _pump(tester, items: [_memoryOne]);

      expect(find.text('Our Story'), findsOneWidget);
      expect(find.text('Beach Day'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);
    });

    testWidgets('the sort toggle flips the ascending/descending icon', (
      tester,
    ) async {
      await _pump(tester, items: [_memoryOne]);

      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    });

    testWidgets('the storybook toggle switches into storybook mode', (
      tester,
    ) async {
      await _pump(tester, items: [_memoryOne]);

      expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.auto_stories_rounded));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
    });

    testWidgets('editing the story title writes through to CoupleSession', (
      tester,
    ) async {
      final session = CoupleSession();
      await _pump(tester, items: [_memoryOne], session: session);

      await tester.tap(find.text('Our Story'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Our New Story');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(session.storyTitle, 'Our New Story');
    });
  });

  // ui-ux-pro-max "predictable back": closing the new-memory form with a
  // draft used to throw it away silently.
  group('AddItemDialog discard guard', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            timelineControllerProvider.overrideWith(
              () => _SeededTimeline(
                const TimelineState(items: [], isLoading: false),
              ),
            ),
            workspaceControllerProvider.overrideWith(
              () => _SeededWorkspace(
                const WorkspaceState(storyTitle: 'Our Story'),
              ),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddItemDialog()),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('New Memory'), findsOneWidget);
    }

    testWidgets('closing an empty form needs no confirmation', (tester) async {
      await openDialog(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this memory?'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('closing with a draft asks, and Keep editing keeps it', (
      tester,
    ) async {
      await openDialog(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., Our First Date'),
        'Picnic',
      );
      // Let the setState from typing rebuild PopScope before closing.
      await tester.pump();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this memory?'), findsOneWidget);

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('New Memory'), findsOneWidget);
      expect(find.text('Picnic'), findsWidgets);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('New Memory'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });
}

// ---- a11y sweep harness (generated) ----
const _sweepTheme = String.fromEnvironment(
  'SWEEP_THEME',
  defaultValue: 'offWhite',
);
const _sweepFile = 'timeline_tab_test.dart';

void testWidgets(
  String description,
  WidgetTesterCallback callback, {
  bool? skip,
  Timeout? timeout,
  bool semanticsEnabled = true,
  TestVariant<Object?> variant = const DefaultTestVariant(),
  dynamic tags,
  int? retry,
}) {
  ft.testWidgets(
    description,
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'app_settings',
        jsonEncode(
          AppSettings(
            currentTheme: ThemeType.values.byName(_sweepTheme),
          ).toJson(),
        ),
      );
      await callback(tester);
      final done = Completer<void>();
      runZonedGuarded(
        () async {
          try {
            await _evaluate(tester, description);
          } finally {
            done.complete();
          }
        },
        (e, _) {
          // google_fonts can't download in tests; its failed loads surface
          // during the contrast check's real-async rendering. Anything else is
          // a genuine failure.
          if (!'$e'.contains('Failed to load font')) throw e;
        },
      );
      await done.future;
    },
    skip: skip,
    timeout: timeout,
    semanticsEnabled: semanticsEnabled,
    variant: variant,
    tags: tags,
  );
}

Future<void> _evaluate(WidgetTester tester, String description) async {
  final handle = tester.ensureSemantics();
  await tester.pump();
  for (final g in <String, AccessibilityGuideline>{
    'tap-android': androidTapTargetGuideline,
    'tap-ios': iOSTapTargetGuideline,
    'labeled': labeledTapTargetGuideline,
    'contrast': textContrastGuideline,
  }.entries) {
    Evaluation result;
    try {
      result = await g.value.evaluate(tester);
    } catch (e) {
      result = Evaluation.fail('evaluate threw: $e');
    }
    if (!result.passed) {
      File('build/a11y_sweep.txt').writeAsStringSync(
        '${[_sweepTheme, _sweepFile, description, g.key, (result.reason ?? '').replaceAll('\n', ' | ')].join('\t')}\n',
        mode: FileMode.append,
      );
    }
  }
  handle.dispose();
}
