import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/mood/daily_mood_controller.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';
import 'package:days_together/shared/widgets/scroll_reveal.dart';

class TogetherTab extends ConsumerWidget {
  const TogetherTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;
    final bucketList = ref.watch(bucketListControllerProvider);
    final dailyMood = ref.watch(dailyMoodControllerProvider);

    Widget card({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) => _buildFeatureCard(
      context: context,
      theme: theme,
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Together',
              style: AppTypography.display(
                fontSize: 32,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Plans, dates and keepsakes for the two of you',
              style: AppTypography.body(
                fontSize: 14,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: GridView.count(
                padding: const EdgeInsets.only(bottom: 120),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: [
                  // Tiles rise in, a beat apart (instant under reduced motion).
                  for (final (i, tile) in <Widget>[
                    card(
                      icon: Icons.checklist_rounded,
                      title: 'Bucket List',
                      subtitle:
                          '${bucketList.completedItems} of ${bucketList.totalItems} done',
                      onTap: () => context.push(Routes.bucketList),
                    ),
                    card(
                      icon: Icons.monitor_heart_outlined,
                      title: 'Love Meter',
                      subtitle: dailyMood.hasLoggedToday
                          ? 'Today ${dailyMood.todayMood?.moodScore}/10'
                          : 'Log how today feels',
                      onTap: () => context.push(Routes.loveMeter),
                    ),
                    card(
                      icon: Icons.card_giftcard_outlined,
                      title: 'Gift Ideas',
                      subtitle: 'Reminders before the day',
                      onTap: () => context.push(Routes.gifts),
                    ),
                    card(
                      icon: Icons.calendar_today_outlined,
                      title: 'Calendar',
                      subtitle: 'Anniversaries and plans',
                      onTap: () => context.push(Routes.calendar),
                    ),
                    card(
                      icon: Icons.badge_outlined,
                      title: 'Love License',
                      subtitle: 'Your relationship license',
                      onTap: () => context.push(Routes.license),
                    ),
                    card(
                      icon: Icons.style_outlined,
                      title: 'Topic Cards',
                      subtitle: 'Questions to talk through',
                      onTap: () => context.push(Routes.topicCards),
                    ),
                    card(
                      icon: Icons.sticky_note_2_outlined,
                      title: 'Scrapbook',
                      subtitle: 'Notes, doodles and photos',
                      onTap: () => context.push(Routes.notes),
                    ),
                    card(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Love Chat',
                      subtitle: 'Messages between you two',
                      onTap: () => context.push(Routes.chat),
                    ),
                  ].indexed)
                    ScrollReveal(
                      delay: Duration(milliseconds: 45 * i),
                      child: tile,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard({
    required BuildContext context,
    required LoveStoryTheme theme,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: PressableOpacity(
          onTap: onTap,
          child: GlassContainer(
            padding: const EdgeInsets.all(16),
            borderRadius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 20, color: theme.secondaryTextColor),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.title(
                        color: theme.textColor,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTypography.caption(
                        color: theme.secondaryTextColor,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
