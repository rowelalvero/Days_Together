// GlassContainer's card fill is translucent by design (it sits on the
// page); as the root of a sheet or dialog shown with a transparent
// background, that let the content behind it show through -- found on
// device in the 2026-11-30 E2E run (chat's "Delete Message" sheet). `sheet:
// true` paints the theme's opaque sheet surface instead.

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/models/app_settings.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:flutter_test/flutter_test.dart';

Color _fillOf(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.descendant(
      of: find.byType(GlassContainer),
      matching: find.byType(Container),
    ),
  );
  return (box.decoration! as BoxDecoration).color!;
}

Future<void> _pump(
  WidgetTester tester, {
  required bool sheet,
  LoveStoryTheme? theme,
  Brightness brightness = Brightness.dark,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness, extensions: [?theme]),
      home: Scaffold(
        body: GlassContainer(sheet: sheet, child: const Text('content')),
      ),
    ),
  );
}

void main() {
  for (final type in [ThemeType.midnightRose, ThemeType.offWhite]) {
    final theme = ThemeManager.getTheme(type);
    final brightness = theme.isDark ? Brightness.dark : Brightness.light;

    testWidgets('${theme.name}: sheet: true paints the opaque sheet surface', (
      tester,
    ) async {
      await _pump(tester, sheet: true, theme: theme, brightness: brightness);
      final fill = _fillOf(tester);
      expect(fill, theme.primaryColor);
      expect(fill.a, 1.0);
      expect(find.text('content'), findsOneWidget);
    });

    testWidgets('${theme.name}: a card keeps the translucent card fill', (
      tester,
    ) async {
      await _pump(tester, sheet: false, theme: theme, brightness: brightness);
      final fill = _fillOf(tester);
      expect(fill, GlassContainer.fillFor(brightness));
      expect(fill.a, lessThan(1.0));
    });
  }

  testWidgets('sheet: true stays opaque without a LoveStoryTheme', (
    tester,
  ) async {
    await _pump(tester, sheet: true);
    expect(_fillOf(tester).a, 1.0);
    expect(find.text('content'), findsOneWidget);
  });
}
