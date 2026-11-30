// SemanticTap: the shared wrapper that makes a custom-drawn tap target a
// real control for screen readers (label, role, state, tap action) and can
// grow its hit area without changing its look.

import 'package:days_together/core/ui/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:days_together/shared/widgets/semantic_tap.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

const _dot = SizedBox(
  width: 20,
  height: 20,
  child: ColoredBox(color: Colors.pink),
);

void main() {
  testWidgets('is one labeled button node that performs the tap', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      _host(
        SemanticTap(label: 'Send message', onTap: () => taps++, child: _dot),
      ),
    );

    expect(
      tester.getSemantics(find.byType(SemanticTap)),
      matchesSemantics(
        label: 'Send message',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.byType(SemanticTap));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('a checked value makes it a checkbox, not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        SemanticTap(
          label: 'Visit Paris',
          checked: true,
          onTap: () {},
          child: _dot,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(SemanticTap)),
      matchesSemantics(
        label: 'Visit Paris',
        hasCheckedState: true,
        isChecked: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('reports selected state and is disabled without onTap', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const SemanticTap(
          label: 'Show both licenses',
          selected: true,
          onTap: null,
          child: _dot,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(SemanticTap)),
      matchesSemantics(
        label: 'Show both licenses',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    handle.dispose();
  });

  testWidgets('minTapTarget grows the hit area, not the visual', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        SemanticTap(
          label: 'Clear',
          minTapTarget: 48,
          onTap: () {},
          child: _dot,
        ),
      ),
    );
    expect(tester.getSize(find.byType(SemanticTap)), const Size(48, 48));
    expect(
      tester.getSize(
        find.descendant(
          of: find.byType(SemanticTap),
          matching: find.byType(ColoredBox),
        ),
      ),
      const Size(20, 20),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  // ui-ux-pro-max "tap feedback": a custom control must visibly react to a
  // press, without shifting layout (opacity only).
  double opacityOf(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(SemanticTap),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  testWidgets('dims while pressed and restores on release', (tester) async {
    await tester.pumpWidget(
      _host(SemanticTap(label: 'Love tap', onTap: () {}, child: _dot)),
    );
    final sizeBefore = tester.getSize(find.byType(SemanticTap));
    expect(opacityOf(tester), 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SemanticTap)),
    );
    await tester.pump();
    expect(opacityOf(tester), SemanticTap.pressedOpacity);
    expect(tester.getSize(find.byType(SemanticTap)), sizeBefore);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(opacityOf(tester), 1);
  });

  testWidgets('a disabled control shows no pressed state', (tester) async {
    await tester.pumpWidget(
      _host(const SemanticTap(label: 'Love tap', onTap: null, child: _dot)),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SemanticTap)),
    );
    await tester.pump();
    expect(opacityOf(tester), 1);
    await gesture.up();
  });
}
