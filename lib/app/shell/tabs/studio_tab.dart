import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/shell/sheets/premium_paywall_sheet.dart';
import 'package:days_together/app/shell/widgets/premium_banner.dart';
import 'package:days_together/app/shell/widgets/studio_card.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/features/relationship/workspace_controller.dart';
import 'package:days_together/app/router/route_names.dart';

/// The "Studio" tab: the love-letter, time-capsule and insights features plus the local premium
/// paywall.
///
/// Its `_buildX` methods and inline `_showPremiumPaywall` bottom sheet
/// were extracted into focused widgets under `app/shell/widgets/` and
/// `app/shell/sheets/` (Migration audit item 6).
class StudioTab extends ConsumerWidget {
  const StudioTab({super.key});

  void _showPremiumPaywall(
    BuildContext context,
    WidgetRef ref,
    LoveStoryTheme theme,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => PremiumPaywallSheet(
        theme: theme,
        onUnlock: () =>
            ref.read(workspaceControllerProvider.notifier).setPremium(true),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;
    final isPremium = ref.watch(workspaceControllerProvider).isPremium;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Love Studio',
              style: AppTypography.display(
                fontSize: 32,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Letters, time capsules and insights',
              style: AppTypography.body(
                fontSize: 14,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 24),
            if (!isPremium) ...[
              PremiumBanner(
                theme: theme,
                onUpgrade: () => _showPremiumPaywall(context, ref, theme),
              ),
              const SizedBox(height: 24),
            ],
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  StudioCard(
                    icon: Icons.edit_note_rounded,
                    title: 'AI Love Letter Generator',
                    desc:
                        'Pick a memory and get a draft letter to edit and send',
                    isPremium: true,
                    isUnlocked: isPremium,
                    theme: theme,
                    onTap: () {
                      if (isPremium) {
                        context.push(Routes.studioLoveLetter);
                      } else {
                        _showPremiumPaywall(context, ref, theme);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  StudioCard(
                    icon: Icons.mark_email_unread_outlined,
                    title: 'Future Time Capsule',
                    desc: 'Seal a letter today and choose the day it opens',
                    isPremium: false,
                    isUnlocked: true,
                    theme: theme,
                    onTap: () {
                      context.push(Routes.timeCapsule);
                    },
                  ),
                  const SizedBox(height: 12),
                  StudioCard(
                    icon: Icons.query_stats_rounded,
                    title: 'Relationship Insights',
                    desc: 'Milestones, moods and shared stats over time',
                    isPremium: true,
                    isUnlocked: isPremium,
                    theme: theme,
                    onTap: () {
                      if (isPremium) {
                        context.push(Routes.studioInsights);
                      } else {
                        _showPremiumPaywall(context, ref, theme);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
