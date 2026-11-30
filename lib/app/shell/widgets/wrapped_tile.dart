import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/date_stamp.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';

/// The "Days Together Wrapped" entry on [SettingsTab]. Extracted from its
/// `_buildWrappedTile` (Migration audit item 6).
///
/// A quiet card whose one detail is the year set inside a hairline
/// postmark -- the app's date-stamp signature, used where a date is the
/// point (milestones, anniversaries, capsule open dates, the Wrapped year).
class WrappedTile extends StatelessWidget {
  const WrappedTile({super.key, required this.theme, required this.onTap});

  final LoveStoryTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final year = DateTime.now().year;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: PressableOpacity(
          onTap: onTap,
          child: GlassContainer(
            borderRadius: 16,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                DateStamp(label: '$year', theme: theme),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Days Together Wrapped',
                        style: AppTypography.title(
                          fontSize: 15,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your $year year in review',
                        style: AppTypography.caption(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.play_arrow_rounded,
                  color: theme.accentColor,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
