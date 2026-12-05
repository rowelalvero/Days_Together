import 'package:uuid/uuid.dart';

class GiftReminder {
  final String id;
  final String title;
  final DateTime date;
  final List<int> reminderDaysBefore; // e.g. [30, 14, 7]
  final bool isEnabled;
  final bool isRecurringYearly;
  final DateTime createdAt;

  GiftReminder({
    String? id,
    required this.title,
    required this.date,
    this.reminderDaysBefore = const [30, 14, 7],
    this.isEnabled = true,
    this.isRecurringYearly = true,
    DateTime? createdAt,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  /// The next occurrence of this reminder's day -- today counts as today
  /// (it used to compare with the time of day, so a reminder for today at
  /// 00:00 had already "passed" and jumped to next year). A 29 February
  /// falls on the 28th in a non-leap year.
  DateTime get nextOccurrence => nextOccurrenceFrom(DateTime.now());

  /// [nextOccurrence] as seen from [now].
  DateTime nextOccurrenceFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime onYear(int year) {
      final leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
      final day = date.month == 2 && date.day == 29 && !leap ? 28 : date.day;
      return DateTime(year, date.month, day, date.hour, date.minute);
    }

    final thisYear = onYear(now.year);
    final thisYearDay = DateTime(thisYear.year, thisYear.month, thisYear.day);
    return thisYearDay.isBefore(today) ? onYear(now.year + 1) : thisYear;
  }

  /// Whole calendar days until the next occurrence; 0 means today.
  int get daysUntil => daysUntilFrom(DateTime.now());

  /// [daysUntil] as seen from [now].
  int daysUntilFrom(DateTime now) {
    final next = nextOccurrenceFrom(now);
    // UTC dates, so a daylight-saving change can't shorten a day.
    return DateTime.utc(
      next.year,
      next.month,
      next.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  GiftReminder copyWith({
    String? id,
    String? title,
    DateTime? date,
    List<int>? reminderDaysBefore,
    bool? isEnabled,
    bool? isRecurringYearly,
    DateTime? createdAt,
  }) {
    return GiftReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      date: date ?? this.date,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      isEnabled: isEnabled ?? this.isEnabled,
      isRecurringYearly: isRecurringYearly ?? this.isRecurringYearly,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': date.toIso8601String(),
    'reminderDaysBefore': reminderDaysBefore,
    'isEnabled': isEnabled,
    'isRecurringYearly': isRecurringYearly,
    'createdAt': createdAt.toIso8601String(),
  };

  factory GiftReminder.fromJson(Map<String, dynamic> json) {
    return GiftReminder(
      id: json['id'] as String?,
      title: json['title'] as String? ?? '',
      date: DateTime.parse(json['date'] as String),
      reminderDaysBefore:
          (json['reminderDaysBefore'] as List?)
              ?.map((e) => e as int)
              .toList() ??
          [30, 14, 7],
      isEnabled: json['isEnabled'] as bool? ?? true,
      isRecurringYearly: json['isRecurringYearly'] as bool? ?? true,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }
}
