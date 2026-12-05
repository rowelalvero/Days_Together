import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/calendar/calendar_controller.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';

/// Dashboard row for the shared calendar: the next upcoming date and how far
/// away it is.
class SharedCalendarBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const SharedCalendarBentoCard({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final events = ref.watch(calendarControllerProvider).events.toList()
          ..sort((a, b) => a.date.compareTo(b.date));
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final upcoming = events.where((e) {
          final day = DateTime(e.date.year, e.date.month, e.date.day);
          return !day.isBefore(today);
        }).toList();

        String detail = 'No upcoming dates';
        String? meta;
        if (upcoming.isNotEmpty) {
          final event = upcoming.first;
          final day = DateTime(
            event.date.year,
            event.date.month,
            event.date.day,
          );
          final daysUntil = day.difference(today).inDays;
          detail = '${event.title} · ${DateFormat('d MMM').format(event.date)}';
          meta = switch (daysUntil) {
            0 => 'Today',
            1 => 'Tomorrow',
            _ => 'in $daysUntil days',
          };
        }

        return DashboardRow(
          icon: Icons.calendar_today_outlined,
          title: 'Calendar',
          detail: detail,
          meta: meta,
          theme: theme,
          onTap: () => context.push(Routes.calendar),
        );
      },
    );
  }
}
