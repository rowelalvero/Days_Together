import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// The "Premium Studio" toggle card on [SettingsTab]. Extracted from its
/// `_buildPremiumGlassCard` (Migration audit item 6).
class PremiumGlassCard extends StatelessWidget {
  const PremiumGlassCard({
    super.key,
    required this.isPremium,
    required this.theme,
    required this.onChanged,
  });

  final bool isPremium;
  final LoveStoryTheme theme;
  final ValueChanged<bool> onChanged;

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
          contentPadding: const EdgeInsets.only(left: 16, right: 8),
          horizontalTitleGap: 12,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.star_outline_rounded,
              color: theme.secondaryTextColor,
              size: 18,
            ),
          ),
          title: Text(
            'Premium Studio',
            style: AppTypography.body(
              color: theme.textColor,
              fontWeight: FontWeight.w500,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            'Demo switch for Love Studio Premium',
            style: AppTypography.caption(
              color: theme.secondaryTextColor,
              fontSize: 12,
            ),
          ),
          trailing: Switch.adaptive(
            value: isPremium,
            onChanged: onChanged,
            activeTrackColor: theme.accentColor,
          ),
        ),
      ),
    );
  }
}
