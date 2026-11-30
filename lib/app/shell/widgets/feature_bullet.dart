import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// One feature row in [PremiumPaywallSheet]. Extracted from
/// [StudioTab]'s `_buildFeatureBullet` (Migration audit item 6).
class FeatureBullet extends StatelessWidget {
  const FeatureBullet({
    super.key,
    required this.icon,
    required this.title,
    required this.desc,
    required this.theme,
  });

  final IconData icon;
  final String title;
  final String desc;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.secondaryTextColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(
                    fontWeight: FontWeight.w500,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: AppTypography.bodyMedium(
                    color: theme.secondaryTextColor,
                    fontSize: 13,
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
