import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The "OR" divider between [AuthScreen]'s form and its Google sign-in
/// button. Extracted from the screen's `build()` (Migration audit item 6).
class OrDivider extends StatelessWidget {
  const OrDivider({super.key, required this.theme});

  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Divider(
            color: theme.textColor.withValues(alpha: 0.08),
            thickness: 1,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'or',
            style: AppTypography.caption(
              color: theme.secondaryTextColor,
              fontSize: 13,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            color: theme.textColor.withValues(alpha: 0.1),
            thickness: 1,
          ),
        ),
      ],
    );
  }
}
