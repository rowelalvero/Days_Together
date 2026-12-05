// PressableOpacity: the tap-only GestureDetector replacement that gives
// custom controls visible press feedback (ui-ux-pro-max "tap feedback")
// without moving anything.

import 'package:days_together/core/ui/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:days_together/shared/widgets/pressable_opacity.dart';

Widget _host(Widget child, {bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: Center(child: child)),
  ),
);

const _box = SizedBox(
  width: 60,
  height: 60,
  child: ColoredBox(color: Colors.pink),
);

double _opacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

void main() {
  testWidgets('taps, dims while pressed and keeps its size', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(PressableOpacity(onTap: () => taps++, child: _box)),
    );
    final size = tester.getSize(find.byType(PressableOpacity));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableOpacity)),
    );
    await tester.pump();
    expect(_opacity(tester), PressableOpacity.pressedOpacity);
    expect(tester.getSize(find.byType(PressableOpacity)), size);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);
    expect(taps, 1);
  });

  testWidgets('a cancelled press (drag away) restores full opacity', (
    tester,
  ) async {
    await tester.pumpWidget(_host(PressableOpacity(onTap: () {}, child: _box)));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableOpacity)),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(0, 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);
  });

  testWidgets('reduced motion makes the dim instant', (tester) async {
    await tester.pumpWidget(
      _host(PressableOpacity(onTap: () {}, child: _box), reduceMotion: true),
    );
    await tester.startGesture(tester.getCenter(find.byType(PressableOpacity)));
    await tester.pump();
    final animated = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(animated.duration, Duration.zero);
    expect(animated.opacity, PressableOpacity.pressedOpacity);
  });

  testWidgets('disabled (no onTap) never dims', (tester) async {
    await tester.pumpWidget(
      _host(const PressableOpacity(onTap: null, child: _box)),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableOpacity)),
    );
    await tester.pump();
    expect(_opacity(tester), 1);
    await gesture.up();
  });
}
