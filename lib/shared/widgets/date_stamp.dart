import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The app's signature detail: a date set in mono inside a hairline
/// postmark, in the accent. Use it only where the date itself is the
/// content (a milestone, an anniversary, a capsule's open date).
class DateStamp extends StatelessWidget {
  const DateStamp({super.key, required this.label, required this.theme});

  final String label;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    final ink = theme.accentTextColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ink.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: AppTypography.captionMono(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
      ),
    );
  }
}
