import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// A generic icon/title/subtitle row on [SettingsTab], with a trailing
/// chevron. Extracted from its `_buildModernTile` (Migration audit item
/// 6).
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.theme,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final LoveStoryTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: 16,
      // Its own Material: the decoration above would otherwise hide the
      // ripple (no tap feedback), which Flutter now also asserts on.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          horizontalTitleGap: 12,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: theme.secondaryTextColor, size: 18),
          ),
          title: Text(
            title,
            style: AppTypography.body(
              color: theme.textColor,
              fontWeight: FontWeight.w500,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: AppTypography.caption(
              color: theme.secondaryTextColor,
              fontSize: 12,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: theme.secondaryTextColor,
            size: 18,
          ),
        ),
      ),
    );
  }
}
