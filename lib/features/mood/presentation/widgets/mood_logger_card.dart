import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/mood/domain/mood_presentation.dart';
import 'package:days_together/shared/widgets/inline_range_slider.dart';
import 'package:days_together/shared/widgets/stateful_button.dart';

/// The mood-score slider and note field on [LoveMeterScreen], shown when
/// today's mood hasn't been logged yet (or is being edited). Extracted
/// from its `_buildMoodLogger` (Migration audit item 6).
class MoodLoggerCard extends StatelessWidget {
  const MoodLoggerCard({
    super.key,
    required this.theme,
    required this.currentScore,
    required this.noteController,
    required this.onScoreChanged,
    required this.onSave,
  });

  final LoveStoryTheme theme;
  final double currentScore;
  final TextEditingController noteController;
  final ValueChanged<double> onScoreChanged;

  /// Awaited, so the button can show saving / saved / failed.
  final Future<void> Function() onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'How is your mood today?',
            style: AppTypography.heading(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            moodEmojiFor(currentScore),
            style: AppTypography.body(fontSize: 70),
          ),
          const SizedBox(height: 8),
          Text(
            moodLabelFor(currentScore),
            style: AppTypography.body(
              fontSize: 16,
              color: theme.accentTextColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          InlineRangeSlider(
            value: currentScore.round(),
            theme: theme,
            onChanged: (v) => onScoreChanged(v.toDouble()),
            semanticFormatter: (v) => '$v, ${moodLabelFor(v.toDouble())}',
          ),
          const SizedBox(height: 24),
          TextField(
            controller: noteController,
            style: AppTypography.body(color: theme.textColor),
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Add a little detail about your day... (optional)',
              hintStyle: AppTypography.body(color: theme.secondaryTextColor),
              filled: true,
              fillColor: theme.textColor.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: theme.textColor.withValues(alpha: 0.1),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: theme.accentColor),
              ),
            ),
          ),
          const SizedBox(height: 24),
          StatefulButton(
            label: "Save Today's Mood",
            doneLabel: 'Mood saved',
            theme: theme,
            height: 50,
            onPressed: onSave,
          ),
        ],
      ),
    );
  }
}
