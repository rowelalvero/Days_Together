@Tags(['a11y-sweep'])
library;

// Widget tests for ThemeSelectorScreen, written before extracting
// _CustomThemeDesignerState's ~5 _buildX methods into real widget classes
// (and relocating the already-proper _ThemeCard/_CustomThemeDesigner/
// _ModeChip classes out of the screen file) -- these pin the screen's
// current rendered behavior so the extraction can be verified rather than
// assumed safe.
//
// ThemeController is seeded through a subclass whose build() returns a
// fixed state, so no SharedPreferences read is involved -- the same
// technique calendar_screen_test.dart uses.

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

import 'package:days_together/features/theme/presentation/pages/theme_selector_screen.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/features/theme/theme_state.dart';
import 'package:days_together/shared/models/app_settings.dart';

class _SeededTheme extends ThemeController {
  _SeededTheme(this._seed);
  final ThemeState _seed;
  @override
  ThemeState build() => _seed;
}

Future<void> _pump(WidgetTester tester, {required ThemeState theme}) async {
  // The theme grid + custom designer overflow the default 800x600 test
  // surface -- a real phone screen is taller.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        themeControllerProvider.overrideWith(() => _SeededTheme(theme)),
      ],
      child: const MaterialApp(home: ThemeSelectorScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ThemeSelectorScreen', () {
    testWidgets('renders the theme grid with all preset names', (tester) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.pink));

      expect(find.text('Themes'), findsOneWidget);
      expect(find.text('Rose Quartz'), findsOneWidget);
      expect(find.text('Midnight Ink'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets(
      'hides the custom designer unless the custom theme is selected',
      (tester) async {
        await _pump(tester, theme: ThemeState(currentTheme: ThemeType.pink));

        expect(find.text('Custom designer'), findsNothing);
      },
    );

    testWidgets('shows the custom designer when custom theme is selected', (
      tester,
    ) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.custom));

      expect(find.text('Custom designer'), findsOneWidget);
      expect(find.text('COLOR SLOTS'), findsOneWidget);
      expect(find.text('PICK A COLOR'), findsOneWidget);
      expect(find.text('MODE'), findsOneWidget);
      expect(find.text('Primary'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
    });

    testWidgets('entering a hex code applies the active color slot', (
      tester,
    ) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.custom));

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter hex (e.g. FF4D6D)'),
        '00FF00',
      );
      await tester.tap(find.byIcon(Icons.check_circle_rounded));
      await tester.pumpAndSettle();

      final settings = ProviderScope.containerOf(
        tester.element(find.byType(ThemeSelectorScreen)),
      ).read(themeControllerProvider).settings;
      expect(settings.customPrimaryColor, 0xFF00FF00);
    });

    testWidgets('selecting a different slot then a swatch applies it', (
      tester,
    ) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.custom));

      await tester.tap(find.text('Secondary'));
      await tester.pumpAndSettle();

      // Two Wraps exist (the slot chips, then the color palette) -- tap the
      // first swatch in the second Wrap, a deterministic target regardless
      // of the palette's exact colors.
      await tester.tap(
        find
            .descendant(
              of: find.byType(Wrap).at(1),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pumpAndSettle();

      final settings = ProviderScope.containerOf(
        tester.element(find.byType(ThemeSelectorScreen)),
      ).read(themeControllerProvider).settings;
      expect(settings.customSecondaryColor, isNot(0xFFC44569));
      expect(settings.customPrimaryColor, 0xFFFF6B9D);
    });

    testWidgets('an incomplete hex code shows an error and changes nothing', (
      tester,
    ) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.custom));

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter hex (e.g. FF4D6D)'),
        'ABC',
      );
      await tester.tap(find.byIcon(Icons.check_circle_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Use 6 hex digits, like FF4D6D'), findsOneWidget);
      final settings = ProviderScope.containerOf(
        tester.element(find.byType(ThemeSelectorScreen)),
      ).read(themeControllerProvider).settings;
      expect(settings.customPrimaryColor, 0xFFFF6B9D);
    });

    testWidgets('shows a readability check for the custom colors', (
      tester,
    ) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.custom));

      expect(find.text('READABILITY'), findsOneWidget);
      expect(find.text('Aa'), findsNWidgets(3));
      // The default custom pink is too light for white text.
      expect(find.textContaining('hard to read on Primary'), findsOneWidget);
    });

    testWidgets('says when Dark mode was overridden for readability', (
      tester,
    ) async {
      await _pump(
        tester,
        theme: ThemeState(
          currentTheme: ThemeType.custom,
          settings: AppSettings(
            currentTheme: ThemeType.custom,
            customPrimaryColor: 0xFFFFC4D6,
            customSecondaryColor: 0xFFFFF0F5,
            customBackgroundColor: 0xFFFFF8FA,
            customIsDark: true,
          ),
        ),
      );

      expect(find.text('Easy to read'), findsOneWidget);
      expect(find.textContaining('Using dark text'), findsOneWidget);
    });

    testWidgets('toggling Light mode applies it', (tester) async {
      await _pump(tester, theme: ThemeState(currentTheme: ThemeType.custom));

      final before = ProviderScope.containerOf(
        tester.element(find.byType(ThemeSelectorScreen)),
      ).read(themeControllerProvider).settings;
      expect(before.customIsDark, isTrue);

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();

      final after = ProviderScope.containerOf(
        tester.element(find.byType(ThemeSelectorScreen)),
      ).read(themeControllerProvider).settings;
      expect(after.customIsDark, isFalse);
    });
  });
}

// ---- a11y sweep harness (generated) ----
const _sweepTheme = String.fromEnvironment(
  'SWEEP_THEME',
  defaultValue: 'offWhite',
);
const _sweepFile = 'theme_selector_screen_test.dart';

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
