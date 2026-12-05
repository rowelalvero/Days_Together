import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/features/mood/daily_mood_controller.dart';

/// Dashboard row for today's couple question: the question itself and who
/// has answered.
class DailySyncBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const DailySyncBentoCard({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final question = ref.watch(dailyMoodControllerProvider).todayQuestion;
        final answered = question?.myAnswer != null;
        final partnerAnswered = question?.partnerAnswer != null;

        final String meta;
        if (answered && partnerAnswered) {
          meta = 'Both answered';
        } else if (answered) {
          meta = 'Waiting for partner';
        } else if (partnerAnswered) {
          meta = 'Partner answered';
        } else {
          meta = 'Not answered';
        }

        return DashboardRow(
          icon: Icons.question_answer_outlined,
          title: "Today's question",
          detail: question?.question ?? 'Today’s question isn’t here yet',
          meta: question == null ? null : meta,
          theme: theme,
          onTap: () => context.push(Routes.loveMeter),
        );
      },
    );
  }
}
