@Tags(['a11y-sweep'])
library;

// Widget tests for CreateCoupleCodeScreen, written before extracting its
// inline connection-code/recovery-code cards and its `_buildButton` helper
// into real widget classes -- these pin the screen's current rendered
// behavior so the extraction can be verified rather than assumed safe.
//
// The seeded WorkspaceState always includes a non-null coupleCode: with a
// null one, initState's `_code = coupleCode ?? workspace.generateCoupleCode()`
// falls through to CoupleSession.generateCoupleCode(), which calls
// createRelationshipWorkspace() -- a real Supabase RPC plus key-management
// I/O this test environment never initializes. workspace.refreshPairingCode()
// (also fired from initState) is safe: it returns immediately whenever
// CoupleSession.coupleId is null, which it is for every seeded session
// here.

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
import 'package:days_together/features/authentication/presentation/pages/create_couple_code_screen.dart';
import 'package:days_together/features/relationship/workspace_controller.dart';
import 'package:days_together/features/relationship/workspace_state.dart';

class _SeededWorkspace extends WorkspaceController {
  _SeededWorkspace(this._seed);
  final WorkspaceState _seed;
  @override
  WorkspaceState build() => _seed;
}

Future<void> _pump(
  WidgetTester tester, {
  CoupleSession? session,
  WorkspaceState workspace = const WorkspaceState(
    coupleCode: 'ABC123',
    recoveryCode: 'XYZ-000',
  ),
}) async {
  // The code card + recovery card + continue button overflow the default
  // 800x600 test surface -- a real phone screen is taller.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        coupleSessionProvider.overrideWithValue(session ?? CoupleSession()),
        workspaceControllerProvider.overrideWith(
          () => _SeededWorkspace(workspace),
        ),
      ],
      child: const MaterialApp(home: CreateCoupleCodeScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CreateCoupleCodeScreen', () {
    testWidgets('renders the code, recovery code, and continue button', (
      tester,
    ) async {
      await _pump(tester);

      // The code is shown in two halves for readability.
      expect(find.text('ABC'), findsOneWidget);
      expect(find.text('123'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Connection code: A B C 1 2 3'),
        findsOneWidget,
      );
      expect(find.text('XYZ-000'), findsOneWidget);
      expect(find.text('Copy Code'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Get a new code'), findsOneWidget);
      expect(find.text('Save your recovery code to continue.'), findsOneWidget);
      expect(find.text('Copy Recovery Code'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);

      // Enabled from the start (ui-ux-pro-max "submit button not
      // pre-disabled"): an early tap explains what is missing instead.
      final continueButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNotNull);
    });

    testWidgets(
      'Continue before confirming the recovery code shows a reminder and stays',
      (tester) async {
        final session = CoupleSession();
        await _pump(tester, session: session);

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('saved my recovery code” above to continue'),
          findsOneWidget,
        );
        expect(find.text('Save your recovery code to continue.'), findsNothing);
        expect(find.text('Invite your partner'), findsOneWidget);
        expect(find.text('XYZ-000'), findsOneWidget);
        expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

        // Ticking the box clears the reminder.
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(find.textContaining('above to continue'), findsNothing);
      },
    );

    testWidgets('copying the code shows a confirmation, then reverts', (
      tester,
    ) async {
      await _pump(tester);

      await tester.tap(find.text('Copy Code'));
      await tester.pump();

      expect(find.text('Copied'), findsOneWidget);
      expect(find.text('Copy Code'), findsNothing);

      await tester.pump(const Duration(seconds: 3));

      expect(find.text('Copy Code'), findsOneWidget);
    });

    testWidgets('copying the recovery code shows a confirmation', (
      tester,
    ) async {
      await _pump(tester);

      await tester.tap(find.text('Copy Recovery Code'));
      await tester.pump();

      expect(find.text('Copied'), findsOneWidget);

      // Let the 2-second revert timer fire so it isn't still pending when
      // the test ends.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('checking the recovery confirmation hides the reminder', (
      tester,
    ) async {
      await _pump(tester);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      final continueButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNotNull);
      expect(find.text('Save your recovery code to continue.'), findsNothing);
    });

    testWidgets(
      'tapping Continue clears the recovery code and moves to Genesis',
      (tester) async {
        final session = CoupleSession();
        await _pump(tester, session: session);

        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(session.recoveryCode, isNull);
        expect(find.text('Invite your partner'), findsNothing);
      },
    );

    testWidgets('tapping the confirmation label also checks the box', (
      tester,
    ) async {
      await _pump(tester);

      await tester.tap(
        find.text('I\'ve saved my recovery code somewhere safe.'),
      );
      await tester.pumpAndSettle();

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });

    testWidgets('Back asks before canceling the workspace', (tester) async {
      await _pump(tester);
      expect(find.text('Invite your partner'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Leave without connecting?'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();

      expect(find.text('Leave without connecting?'), findsNothing);
      expect(find.text('Invite your partner'), findsOneWidget);
    });
  });
}

// ---- a11y sweep harness (generated) ----
const _sweepTheme = String.fromEnvironment(
  'SWEEP_THEME',
  defaultValue: 'offWhite',
);
const _sweepFile = 'create_couple_code_screen_test.dart';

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
