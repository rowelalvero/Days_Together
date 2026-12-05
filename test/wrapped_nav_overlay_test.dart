// The overlay's tap zones sit above Wrapped's PageView and stop hit-testing
// there, so swipes must be handled by the overlay itself (found on device
// in the 2026-11-30 E2E run: "Tap or swipe to begin" ignored swipes).

import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/wrapped/presentation/widgets/wrapped_nav_overlay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> calls;

  Future<void> pump(WidgetTester tester) {
    calls = [];
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WrappedNavOverlay(
            onNext: () => calls.add('next'),
            onPrevious: () => calls.add('previous'),
            onSkip: () => calls.add('skip'),
          ),
        ),
      ),
    );
  }

  testWidgets('a right-to-left swipe goes to the next page', (tester) async {
    await pump(tester);
    await tester.flingFrom(const Offset(600, 300), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
    expect(calls, ['next']);
  });

  testWidgets('a left-to-right swipe goes back, from either tap zone', (
    tester,
  ) async {
    await pump(tester);
    await tester.flingFrom(const Offset(100, 300), const Offset(400, 0), 1500);
    await tester.flingFrom(const Offset(500, 300), const Offset(250, 0), 1500);
    await tester.pumpAndSettle();
    expect(calls, ['previous', 'previous']);
  });

  testWidgets('taps still page, and a slow drag does nothing', (tester) async {
    await pump(tester);
    await tester.tapAt(const Offset(700, 300));
    await tester.tapAt(const Offset(60, 300));
    await tester.timedDragFrom(
      const Offset(600, 300),
      const Offset(-40, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(calls, ['next', 'previous']);
  });
}
