import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/cupertino.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/models/app_settings.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// Wheel-style date and time selection in a bottom sheet -- the app's
/// replacement for Material's calendar/clock dialogs. Same contract as
/// [showDatePicker] / [showTimePicker]: the picked value on Done, null on
/// Cancel or dismiss.
Future<DateTime?> showWheelDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String title = 'Choose a date',
}) {
  return _showWheel<DateTime>(
    context: context,
    title: title,
    mode: CupertinoDatePickerMode.date,
    initial: _clampDate(DateUtils.dateOnly(initialDate), firstDate, lastDate),
    minimum: DateUtils.dateOnly(firstDate),
    maximum: lastDate,
    result: (value) => DateUtils.dateOnly(value),
  );
}

/// See [showWheelDatePicker].
Future<TimeOfDay?> showWheelTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String title = 'Choose a time',
}) {
  final now = DateTime.now();
  return _showWheel<TimeOfDay>(
    context: context,
    title: title,
    mode: CupertinoDatePickerMode.time,
    initial: DateTime(
      now.year,
      now.month,
      now.day,
      initialTime.hour,
      initialTime.minute,
    ),
    result: TimeOfDay.fromDateTime,
  );
}

DateTime _clampDate(DateTime value, DateTime first, DateTime last) =>
    value.isBefore(first) ? first : (value.isAfter(last) ? last : value);

Future<T?> _showWheel<T>({
  required BuildContext context,
  required String title,
  required CupertinoDatePickerMode mode,
  required DateTime initial,
  required T Function(DateTime) result,
  DateTime? minimum,
  DateTime? maximum,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => WheelPickerSheet<T>(
      title: title,
      mode: mode,
      initial: initial,
      minimum: minimum,
      maximum: maximum,
      result: result,
    ),
  );
}

/// The sheet behind [showWheelDatePicker] / [showWheelTimePicker].
class WheelPickerSheet<T> extends StatefulWidget {
  const WheelPickerSheet({
    super.key,
    required this.title,
    required this.mode,
    required this.initial,
    required this.result,
    this.minimum,
    this.maximum,
  });

  final String title;
  final CupertinoDatePickerMode mode;
  final DateTime initial;
  final DateTime? minimum;
  final DateTime? maximum;
  final T Function(DateTime) result;

  @override
  State<WheelPickerSheet<T>> createState() => _WheelPickerSheetState<T>();
}

class _WheelPickerSheetState<T> extends State<WheelPickerSheet<T>> {
  late DateTime _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme =
        Theme.of(context).extension<LoveStoryTheme>() ??
        ThemeManager.getTheme(ThemeType.offWhite);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    return GlassContainer(
      sheet: true,
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: theme.textColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.secondaryTextColor,
                    minimumSize: const Size(64, 48),
                  ),
                  child: const Text('Cancel'),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: AppTypography.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, widget.result(_value)),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.accentTextColor,
                    minimumSize: const Size(64, 48),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Done'),
                ),
              ],
            ),
            SizedBox(
              height: 216,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: theme.isDark ? Brightness.dark : Brightness.light,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: AppTypography.body(
                      fontSize: 21,
                      color: theme.textColor,
                    ),
                  ),
                ),
                child: CupertinoDatePicker(
                  mode: widget.mode,
                  initialDateTime: widget.initial,
                  minimumDate: widget.minimum,
                  maximumDate: widget.maximum,
                  use24hFormat: use24h,
                  onDateTimeChanged: (value) => _value = value,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
