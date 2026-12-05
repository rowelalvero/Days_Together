import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/features/mood/daily_mood_controller.dart';
import 'package:days_together/features/mood/daily_mood_state.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';

/// Dashboard card for today's moods: each partner's face and score, and the
/// day's note.
class DailyMoodBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const DailyMoodBentoCard({super.key, required this.theme});

  /// The face for a 1-10 mood score. The faces are the mood data the user
  /// picked, so they stay emoji; a missing score has no face.
  static String? getMoodEmoji(int? score) {
    if (score == null) return null;
    if (score <= 2) return '😢';
    if (score <= 4) return '😐';
    if (score <= 6) return '🙂';
    if (score <= 8) return '😊';
    return '🥰';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final dailyMood = ref.watch(dailyMoodControllerProvider);
        final isPaired = ref.watch(sessionControllerProvider).isPaired;
        final partnerName = ref.watch(profileControllerProvider).partnerName;

        return DashboardCard(
          onTap: () => context.push(Routes.loveMeter),
          header: DashboardCardHeader(
            icon: Icons.emoji_emotions_outlined,
            title: 'Daily mood',
            meta: dailyMood.todayMood == null ? 'Not logged' : null,
            theme: theme,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMoodContent(isPaired, dailyMood, partnerName),
              ..._buildNotePreview(isPaired, dailyMood, partnerName),
            ],
          ),
        );
      },
    );
  }

  /// The day's mood note, shown under the scores.
  ///
  /// Prefers the partner's note over your own: yours you already wrote, while
  /// theirs is the part of their check-in the dashboard otherwise gives no
  /// sign of. Falls back to your own note when they haven't written one, so a
  /// logged mood still reads back. Returns an empty list when there is
  /// nothing to show, so the card keeps its height.
  List<Widget> _buildNotePreview(
    bool isPaired,
    DailyMoodState dailyMood,
    String? partnerName,
  ) {
    String? textOf(String? note) {
      final trimmed = note?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    }

    final partnerNote = isPaired
        ? textOf(dailyMood.partnerTodayMood?.note)
        : null;
    final note = partnerNote ?? textOf(dailyMood.todayMood?.note);
    if (note == null) return const [];

    // Always attributed: with both scores above it, an unlabelled quote would
    // be ambiguous about who wrote it.
    final author = partnerNote != null ? _partnerLabel(partnerName) : 'You';

    return [
      const SizedBox(height: 16),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.textColor.withValues(alpha: 0.08)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            // Written content, so it is set in the reading face.
            Text(
              '"$note"',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.spectral(
                fontSize: 15,
                color: theme.textColor,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  String _partnerLabel(String? partnerName) =>
      (partnerName == null || partnerName.trim().isEmpty)
      ? 'Partner'
      : partnerName.trim();

  Widget _buildMoodContent(
    bool isPaired,
    DailyMoodState dailyMood,
    String? partnerName,
  ) {
    Widget readout(String label, int? score) {
      final face = getMoodEmoji(score);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (face != null) ...[
                Text(face, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
              ],
              Text(
                score != null ? '$score/10' : 'Not yet',
                style: AppTypography.bodyMono(
                  fontSize: 15,
                  color: score != null
                      ? theme.textColor
                      : theme.secondaryTextColor,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ],
      );
    }

    final mine = readout('You', dailyMood.todayMood?.moodScore);
    if (!isPaired) return mine;

    return Row(
      children: [
        Expanded(child: mine),
        const SizedBox(width: 16),
        Expanded(
          child: readout(
            _partnerLabel(partnerName),
            dailyMood.partnerTodayMood?.moodScore,
          ),
        ),
      ],
    );
  }
}
