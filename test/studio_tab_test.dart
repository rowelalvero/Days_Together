// Widget tests for StudioTab. Its cards navigate via go_router, so they are
// checked for correct rendering only, never tapped -- this app deliberately
// avoids pumping a real GoRouter in widget tests (see
// test/app_router_test.dart's own doc comment).

import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:days_together/app/shell/tabs/studio_tab.dart';
import 'package:days_together/core/session/couple_session.dart';

Future<void> _pump(WidgetTester tester) async {
  // The studio card list overflows the default 800x600 test surface -- a
  // real phone screen is taller.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [coupleSessionProvider.overrideWithValue(CoupleSession())],
      child: const MaterialApp(home: Scaffold(body: StudioTab())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('StudioTab', () {
    testWidgets('renders the header and all three studio cards', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('Love Studio'), findsOneWidget);
      expect(find.text('Letters, time capsules and insights'), findsOneWidget);
      expect(find.text('AI Love Letter Generator'), findsOneWidget);
      expect(find.text('Future Time Capsule'), findsOneWidget);
      expect(find.text('Relationship Insights'), findsOneWidget);
    });

    testWidgets('has no paywall: every card is open, with no lock icons', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('AI Love Letter Generator'), findsOneWidget);
      expect(find.text('Relationship Insights'), findsOneWidget);
      expect(find.text('See Premium'), findsNothing);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
    });
  });
}
