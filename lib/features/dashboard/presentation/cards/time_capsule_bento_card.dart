import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/features/love_studio/time_capsule_controller.dart';

/// Dashboard row for time capsules: when the next sealed letter opens, and
/// how many are sealed.
class TimeCapsuleBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const TimeCapsuleBentoCard({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final sealed = ref.watch(timeCapsuleControllerProvider).lockedCapsules;

        final String detail;
        if (sealed.isEmpty) {
          detail = 'Seal a letter today and choose the day it opens';
        } else {
          final openDate = sealed.first.openDate.toLocal();
          final now = DateTime.now();
          // Calendar days, like the calendar row: elapsed hours truncated
          // to whole days read one short ("in 6 days" for a week out).
          final daysLeft = DateTime(
            openDate.year,
            openDate.month,
            openDate.day,
          ).difference(DateTime(now.year, now.month, now.day)).inDays;
          final date = DateFormat('d MMM yyyy').format(openDate);
          if (!openDate.isAfter(now)) {
            detail = 'Ready to open';
          } else if (daysLeft == 0) {
            detail = 'Next opens today';
          } else if (daysLeft == 1) {
            detail = 'Next opens tomorrow, $date';
          } else {
            detail = 'Next opens $date, in $daysLeft days';
          }
        }

        return DashboardRow(
          icon: Icons.mark_email_unread_outlined,
          title: 'Time capsules',
          detail: detail,
          meta: sealed.isEmpty ? null : '${sealed.length} sealed',
          theme: theme,
          onTap: () => context.push(Routes.timeCapsule),
        );
      },
    );
  }
}
