import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// One feature card in [StudioTab]'s list (AI Love Letter Generator,
/// Future Time Capsule, Relationship Insights). Extracted from its
/// `_buildStudioCard` (Migration audit item 6).
class StudioCard extends StatelessWidget {
  const StudioCard({
    super.key,
    required this.icon,
    required this.title,
    required this.desc,
    required this.isPremium,
    required this.isUnlocked,
    required this.theme,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String desc;
  final bool isPremium;
  final bool isUnlocked;
  final LoveStoryTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.textColor.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.textColor.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: theme.secondaryTextColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: AppTypography.title(
                              color: theme.textColor,
                              fontSize: 15,
                            ),
                          ),
                          if (isPremium) ...[
                            const SizedBox(width: 8),
                            Icon(
                              isUnlocked
                                  ? Icons.star_rounded
                                  : Icons.lock_outline_rounded,
                              color: theme.secondaryTextColor,
                              size: 14,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        desc,
                        style: AppTypography.bodyMedium(
                          color: theme.secondaryTextColor,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
