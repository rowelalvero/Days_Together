import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ConsumerWidget, WidgetRef;
import 'package:go_router/go_router.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/shell/widgets/studio_card.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/app/router/route_names.dart';

/// The "Studio" tab: the love-letter, time-capsule and insights features.
class StudioTab extends ConsumerWidget {
  const StudioTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Love Studio',
              style: AppTypography.display(
                fontSize: 32,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Letters, time capsules and insights',
              style: AppTypography.body(
                fontSize: 14,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  StudioCard(
                    icon: Icons.edit_note_rounded,
                    title: 'AI Love Letter Generator',
                    desc:
                        'Pick a memory and get a draft letter to edit and send',
                    theme: theme,
                    onTap: () => context.push(Routes.studioLoveLetter),
                  ),
                  const SizedBox(height: 12),
                  StudioCard(
                    icon: Icons.mark_email_unread_outlined,
                    title: 'Future Time Capsule',
                    desc: 'Seal a letter today and choose the day it opens',
                    theme: theme,
                    onTap: () => context.push(Routes.timeCapsule),
                  ),
                  const SizedBox(height: 12),
                  StudioCard(
                    icon: Icons.query_stats_rounded,
                    title: 'Relationship Insights',
                    desc: 'Milestones, moods and shared stats over time',
                    theme: theme,
                    onTap: () => context.push(Routes.studioInsights),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
