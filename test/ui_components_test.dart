// The shared UI components converted from the BeUI spec (2026-12-01):
// behavior, accessibility and reduced motion for each.

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/models/app_settings.dart';
import 'package:days_together/shared/widgets/action_swap_button.dart';
import 'package:days_together/shared/widgets/app_bottom_sheet.dart';
import 'package:days_together/shared/widgets/app_checkbox.dart';
import 'package:days_together/shared/widgets/bloom_menu.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/shared/widgets/inline_range_slider.dart';
import 'package:days_together/shared/widgets/pull_to_refresh.dart';
import 'package:days_together/shared/widgets/scroll_reveal.dart';
import 'package:days_together/shared/widgets/stateful_button.dart';
import 'package:days_together/shared/widgets/swipe_to_delete.dart';
import 'package:days_together/shared/widgets/wheel_picker.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:async';

final _theme = ThemeManager.getTheme(ThemeType.offWhite);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool reduceMotion = false,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: [_theme]),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  group('BloomMenu', () {
    testWidgets('blooms its actions, runs one, and folds', (tester) async {
      final ran = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            floatingActionButton: BloomMenu(
              theme: _theme,
              actions: [
                BloomMenuAction(
                  icon: Icons.add,
                  label: 'Add memory',
                  onPressed: () => ran.add('memory'),
                ),
                BloomMenuAction(
                  icon: Icons.event,
                  label: 'Calendar',
                  onPressed: () => ran.add('calendar'),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byTooltip('Quick actions'), findsOneWidget);
      expect(find.text('Calendar'), findsNothing);

      await tester.tap(find.byTooltip('Quick actions'));
      await tester.pumpAndSettle();
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.byTooltip('Close quick actions'), findsOneWidget);

      await tester.tap(find.byTooltip('Calendar'));
      await tester.pumpAndSettle();
      expect(ran, ['calendar']);
      expect(find.text('Calendar'), findsNothing);
    });
  });

  group('SwipeToDelete', () {
    Future<List<String>> pump(WidgetTester tester) async {
      final deleted = <String>[];
      await _pump(
        tester,
        ListView(
          children: [
            SwipeToDelete(
              dismissKey: const ValueKey('d1'),
              itemName: 'Visit Kyoto',
              theme: _theme,
              onDelete: () => deleted.add('kyoto'),
              child: const ListTile(title: Text('Visit Kyoto')),
            ),
          ],
        ),
      );
      return deleted;
    }

    testWidgets('a swipe asks first; Keep leaves it', (tester) async {
      final deleted = await pump(tester);
      await tester.drag(find.text('Visit Kyoto'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Delete “Visit Kyoto”?'), findsOneWidget);
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect(deleted, isEmpty);
      expect(find.text('Visit Kyoto'), findsOneWidget);
    });

    testWidgets('a confirmed swipe deletes', (tester) async {
      final deleted = await pump(tester);
      await tester.drag(find.text('Visit Kyoto'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(deleted, ['kyoto']);
    });

    testWidgets('screen readers get a Delete action', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      final node = tester.getSemantics(find.text('Visit Kyoto'));
      final labels = node.getSemanticsData().customSemanticsActionIds!.map(
        (id) => CustomSemanticsAction.getAction(id)!.label,
      );
      expect(labels, contains('Delete'));
      handle.dispose();
    });

    testWidgets("the partner's entry is asked about and stays in the list", (
      tester,
    ) async {
      final asked = <String>[];
      await _pump(
        tester,
        ListView(
          children: [
            SwipeToDelete(
              dismissKey: const ValueKey('d2'),
              itemName: 'Visit Kyoto',
              theme: _theme,
              askAuthorName: 'Sam',
              onDelete: () => asked.add('kyoto'),
              child: const ListTile(title: Text('Visit Kyoto')),
            ),
          ],
        ),
      );
      await tester.drag(find.text('Visit Kyoto'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Ask Sam to delete “Visit Kyoto”?'), findsOneWidget);
      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();
      expect(asked, ['kyoto']);
      // Still listed: it goes only once Sam approves.
      expect(find.text('Visit Kyoto'), findsOneWidget);
    });
  });

  group('StatefulButton', () {
    testWidgets('shows progress, then success, then returns to idle', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _pump(
        tester,
        StatefulButton(
          label: 'Save',
          theme: _theme,
          onPressed: () => gate.future,
        ),
      );
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Saving…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
    });

    testWidgets('a failure offers a retry', (tester) async {
      await _pump(
        tester,
        StatefulButton(
          label: 'Save',
          theme: _theme,
          onPressed: () async => throw StateError('offline'),
        ),
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t save. Try again'), findsOneWidget);
    });

    testWidgets('returning false means it did not happen', (tester) async {
      await _pump(
        tester,
        StatefulButton(
          label: 'Save',
          theme: _theme,
          onPressed: () async => false,
        ),
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsNothing);
      expect(find.text('Save'), findsOneWidget);
    });
  });

  group('InlineRangeSlider', () {
    testWidgets('step labels set the value; the slider speaks it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var value = 7;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => InlineRangeSlider(
            value: value,
            theme: _theme,
            onChanged: (v) => setState(() => value = v),
            semanticFormatter: (v) => '$v of 10',
          ),
        ),
      );
      // The step labels are a pointer shortcut; the Slider is the
      // accessible control, and it speaks the formatted value.
      Slider slider() => tester.widget<Slider>(find.byType(Slider));
      expect(slider().value, 7);
      expect(slider().semanticFormatterCallback!(7), '7 of 10');
      await tester.tap(find.text('3'));
      await tester.pump();
      expect(value, 3);
      expect(slider().value, 3);
      handle.dispose();
    });
  });

  group('ScrollReveal', () {
    double opacity(WidgetTester tester) => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byType(ScrollReveal),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    testWidgets('fades in once', (tester) async {
      await _pump(tester, const ScrollReveal(child: Text('hello')));
      expect(opacity(tester), lessThan(0.5));
      await tester.pumpAndSettle();
      expect(opacity(tester), 1);
      expect(find.text('hello'), findsOneWidget);
    });

    testWidgets('is instant under reduce motion', (tester) async {
      await _pump(
        tester,
        const ScrollReveal(child: Text('hello')),
        reduceMotion: true,
      );
      expect(opacity(tester), 1);
    });
  });

  group('ActionSwapButton', () {
    testWidgets('swaps its action and is a labeled button', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      Widget button(String label, {bool active = true}) => ActionSwapButton(
        icon: Icons.favorite,
        label: label,
        onPressed: active ? () => taps++ : null,
        background: Colors.white,
        foreground: Colors.black,
        iconColor: Colors.red,
      );
      await _pump(tester, button('Love Tap'));
      await tester.tap(find.bySemanticsLabel('Love Tap'));
      expect(taps, 1);

      await _pump(tester, button('Connected', active: false));
      await tester.pumpAndSettle();
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Love Tap'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Connected'));
      expect(taps, 1, reason: 'inactive state does nothing');
      handle.dispose();
    });
  });

  group('AppCheckbox', () {
    testWidgets('a labeled checkbox that toggles', (tester) async {
      final handle = tester.ensureSemantics();
      var checked = false;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => AppCheckbox(
            checked: checked,
            label: 'Visit Kyoto',
            theme: _theme,
            onChanged: () => setState(() => checked = !checked),
          ),
        ),
      );
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      await tester.tap(find.bySemanticsLabel('Visit Kyoto'));
      await tester.pumpAndSettle();
      expect(checked, isTrue);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Visit Kyoto')),
        isSemantics(
          label: 'Visit Kyoto',
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('PullToRefresh', () {
    testWidgets('pulling down refreshes', (tester) async {
      var refreshed = 0;
      await _pump(
        tester,
        PullToRefresh(
          theme: _theme,
          onRefresh: () async => refreshed++,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [ListTile(title: Text('one'))],
          ),
        ),
      );
      await tester.fling(find.text('one'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(refreshed, 1);
    });
  });

  group('Wheel pickers', () {
    Future<void> open(
      WidgetTester tester,
      Future<Object?> Function(BuildContext) show,
      List<Object?> results,
    ) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(await show(context)),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('Done returns the date; Cancel returns null', (tester) async {
      final results = <Object?>[];
      Future<Object?> show(BuildContext context) => showWheelDatePicker(
        context: context,
        initialDate: DateTime(2023, 2, 14, 18, 30),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      await open(tester, show, results);
      expect(find.text('Choose a date'), findsOneWidget);
      expect(
        tester.widget<Container>(
          find
              .descendant(
                of: find.byType(GlassContainer),
                matching: find.byType(Container),
              )
              .first,
        ),
        isNotNull,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results.single, DateTime(2023, 2, 14));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(results.last, isNull);
    });

    testWidgets('an initial date outside the range is clamped', (tester) async {
      final results = <Object?>[];
      await open(
        tester,
        (context) => showWheelDatePicker(
          context: context,
          initialDate: DateTime(1990),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        ),
        results,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results.single, DateTime(2000));
    });

    testWidgets('the time picker returns a TimeOfDay', (tester) async {
      final results = <Object?>[];
      await open(
        tester,
        (context) => showWheelTimePicker(
          context: context,
          initialTime: const TimeOfDay(hour: 20, minute: 15),
        ),
        results,
      );
      expect(find.text('Choose a time'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results.single, const TimeOfDay(hour: 20, minute: 15));
    });
  });

  group('showAppBottomSheet', () {
    testWidgets('is an opaque sheet with a title and content', (tester) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppBottomSheet<void>(
              context: context,
              title: 'Message',
              builder: (_) => const Text('Delete Message'),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Message'), findsOneWidget);
      expect(find.text('Delete Message'), findsOneWidget);
      final sheet = tester.widget<GlassContainer>(find.byType(GlassContainer));
      expect(sheet.sheet, isTrue);
    });
  });
}
