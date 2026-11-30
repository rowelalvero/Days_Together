import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The "Love Studio Premium" banner on [StudioTab]. Extracted from
/// its `_buildPremiumBanner` (Migration audit item 6).
class PremiumBanner extends StatelessWidget {
  const PremiumBanner({
    super.key,
    required this.theme,
    required this.onUpgrade,
  });

  final LoveStoryTheme theme;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Love Studio Premium',
                  style: AppTypography.title(
                    color: theme.textColor,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Letter drafts, insights and extra themes',
                  style: AppTypography.body(
                    color: theme.secondaryTextColor,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: onUpgrade,
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.accentColor,
              foregroundColor: theme.onAccentColor,
              elevation: 0,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'See Premium',
              style: AppTypography.button(color: theme.onAccentColor),
            ),
          ),
        ],
      ),
    );
  }
}
