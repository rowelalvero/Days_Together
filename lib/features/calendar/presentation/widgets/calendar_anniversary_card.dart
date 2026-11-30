import 'package:days_together/core/ui/material.dart';

import 'package:days_together/shared/widgets/date_stamp.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The day-detail row shown when the selected day is the couple's
/// anniversary. Extracted from [CalendarScreen]'s `_buildAnniversaryCard`
/// (Migration audit item 6).
class CalendarAnniversaryCard extends StatelessWidget {
  const CalendarAnniversaryCard({
    super.key,
    required this.theme,
    required this.years,
  });

  final LoveStoryTheme theme;

  /// Years since the couple's start date; 0 is the anniversary of the start
  /// date itself.
  final int years;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          DateStamp(label: years == 0 ? 'Day 1' : 'Year $years', theme: theme),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  years == 0 ? 'The Day We Met' : '$years Year Anniversary',
                  style: AppTypography.body(
                    color: theme.textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'A day in your story',
                  style: AppTypography.caption(
                    color: theme.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
