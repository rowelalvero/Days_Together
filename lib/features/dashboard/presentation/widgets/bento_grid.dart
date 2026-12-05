import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/dashboard/presentation/cards/bucket_list_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/daily_mood_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/daily_sync_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/doodle_notes_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/emotional_map_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/love_chat_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/shared_calendar_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/cards/time_capsule_bento_card.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The dashboard's feature section. Features that show content (the latest
/// scrapbook page, today's moods, the mood chart) are cards; features that
/// summarise in a line are rows grouped on one surface. The order is the
/// order the dashboard has always had.
class BentoGrid extends StatelessWidget {
  final LoveStoryTheme theme;

  const BentoGrid({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DoodleNotesBentoCard(theme: theme),
        const SizedBox(height: 12),
        DashboardRowGroup(
          theme: theme,
          children: [SharedCalendarBentoCard(theme: theme)],
        ),
        const SizedBox(height: 12),
        DailyMoodBentoCard(theme: theme),
        const SizedBox(height: 12),
        EmotionalMapBentoCard(theme: theme),
        const SizedBox(height: 12),
        DashboardRowGroup(
          theme: theme,
          children: [
            DailySyncBentoCard(theme: theme),
            BucketListBentoCard(theme: theme),
            TimeCapsuleBentoCard(theme: theme),
            LoveChatBentoCard(theme: theme),
          ],
        ),
      ],
    );
  }
}
