import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/app/shell/widgets/feature_bullet.dart';

/// The "Love Studio Premium" paywall bottom sheet, opened from
/// [StudioTab]. Extracted from its `_showPremiumPaywall` (Migration audit
/// item 6) -- [onUnlock] performs the actual `setPremium(true)` write,
/// which stays on the tab since it's a state mutation, not rendering.
///
/// Shown directly as a `showModalBottomSheet` builder, matching this app's
/// other sheets -- no `.show()` static helper.
class PremiumPaywallSheet extends StatelessWidget {
  const PremiumPaywallSheet({
    super.key,
    required this.theme,
    required this.onUnlock,
  });

  final LoveStoryTheme theme;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: theme.primaryColor,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Love Studio Premium',
            style: AppTypography.heading(fontSize: 24, color: theme.textColor),
          ),
          const SizedBox(height: 8),
          Text(
            'Everything in Love Studio, without limits',
            textAlign: TextAlign.center,
            style: AppTypography.body(
              color: theme.secondaryTextColor,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 24),
          FeatureBullet(
            icon: Icons.edit_note_rounded,
            title: 'AI Love Letter Generator',
            desc: 'Draft a letter from any memory on your timeline',
            theme: theme,
          ),
          FeatureBullet(
            icon: Icons.insights_rounded,
            title: 'Deep Relationship Insights',
            desc: 'Stats, moods and milestones across your relationship',
            theme: theme,
          ),
          FeatureBullet(
            icon: Icons.mark_email_unread_outlined,
            title: 'Unlimited Future Time Capsules',
            desc: 'Seal as many letters as you like, for any date',
            theme: theme,
          ),
          FeatureBullet(
            icon: Icons.palette_outlined,
            title: 'Exclusive App Themes',
            desc: 'Additional color themes for the app',
            theme: theme,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                onUnlock();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Love Studio Premium is on')),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.accentColor,
                foregroundColor: theme.onAccentColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Unlock Premium — \$0.00 (Free Test)',
                style: AppTypography.button(
                  fontSize: 15,
                  color: theme.onAccentColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Local demo, no payment is taken',
            style: AppTypography.caption(
              color: theme.secondaryTextColor,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
