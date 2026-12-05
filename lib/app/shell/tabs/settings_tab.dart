import 'package:days_together/core/ui/material.dart';
import 'package:days_together/core/utils/privacy_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ConsumerWidget, WidgetRef;
import 'package:go_router/go_router.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/shell/dialogs/logout_confirmation_dialog.dart';
import 'package:days_together/app/shell/widgets/liquid_profile_card.dart';
import 'package:days_together/app/shell/widgets/settings_section_header.dart';
import 'package:days_together/app/shell/widgets/settings_tile.dart';
import 'package:days_together/app/shell/widgets/wrapped_tile.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/features/wrapped/wrapped_controller.dart';
import 'package:days_together/shared/widgets/safe_loading_dialog.dart';

/// The "More" tab: profile summary, app settings, and account actions.
///
/// Its `_buildX` methods and inline logout confirmation dialog were
/// extracted into focused widgets under `app/shell/widgets/` and `app/
/// shell/dialogs/` (Migration audit item 6).
class SettingsTab extends ConsumerWidget {
  const SettingsTab({super.key});

  Future<void> _launchWrapped(BuildContext context, WidgetRef ref) async {
    final wrapped = ref.read(wrappedControllerProvider);
    final data = await SafeLoadingDialog.run(
      context: context,
      future: () => wrapped.buildYear(DateTime.now().year),
      loadingMessage: 'Gathering your year...',
    );
    if (!context.mounted) return;
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't load this year's memories. Try again."),
        ),
      );
      return;
    }
    context.push(Routes.wrapped, extra: data);
  }

  void _showLogoutConfirmation(BuildContext context, WidgetRef ref) {
    final theme = ref.read(themeControllerProvider).currentLoveTheme;
    showDialog(
      context: context,
      builder: (ctx) => LogoutConfirmationDialog(
        theme: theme,
        onConfirm: () async {
          // No explicit navigation after this: logging out clears
          // CoupleSession's identity fields, which the router's single
          // redirect (app_router.dart) picks up via refreshListenable
          // and recomputes the correct destination for -- replacing the
          // old pushAndRemoveUntil(AppHome())/popUntil two-strategies
          // split ADR-007 found (this screen previously also imported
          // main.dart just to reach AppHome, a layering violation).
          await ref.read(sessionControllerProvider.notifier).logout();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeControllerProvider).currentLoveTheme;
    final session = ref.watch(sessionControllerProvider);
    final profile = ref.watch(profileControllerProvider);
    final waitingForYou = ref
        .watch(deletionRequestsControllerProvider)
        .incoming(session.userId)
        .length;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: AppTypography.display(
                fontSize: 32,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 24),
            LiquidProfileCard(session: session, profile: profile, theme: theme),
            const SizedBox(height: 32),
            SettingsSectionHeader(title: 'Experience', theme: theme),
            SettingsTile(
              icon: Icons.palette_outlined,
              title: 'App Theme',
              subtitle: theme.name,
              theme: theme,
              onTap: () => context.push(Routes.themeSelector),
            ),
            const SizedBox(height: 8),
            SettingsTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: 'Alerts and quiet hours',
              theme: theme,
              onTap: () => context.push(Routes.notificationSettings),
            ),
            const SizedBox(height: 8),
            WrappedTile(
              theme: theme,
              onTap: () => _launchWrapped(context, ref),
            ),
            const SizedBox(height: 8),
            SettingsTile(
              icon: Icons.history_rounded,
              title: 'Wrapped Archive',
              subtitle: 'Revisit past years',
              theme: theme,
              onTap: () => context.push(Routes.wrappedArchive),
            ),
            const SizedBox(height: 32),
            SettingsSectionHeader(title: 'Connection', theme: theme),
            SettingsTile(
              icon: Icons.favorite_outline_rounded,
              title: 'Relationship Profile',
              subtitle: session.partnerId != null
                  ? 'Connected with partner'
                  : 'Waiting for connection',
              theme: theme,
              onTap: () => context.push(Routes.profile),
            ),
            const SizedBox(height: 8),
            SettingsTile(
              icon: Icons.delete_sweep_outlined,
              title: 'Deletion Requests',
              subtitle: waitingForYou == 0
                  ? 'Asking each other before deleting'
                  : waitingForYou == 1
                  ? '1 waiting for you'
                  : '$waitingForYou waiting for you',
              theme: theme,
              onTap: () => context.push(Routes.deletionRequests),
            ),
            const SizedBox(height: 8),
            SettingsTile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privacy Policy',
              subtitle: 'What we store and who can see it',
              theme: theme,
              onTap: () => openPrivacyPolicy(context),
            ),
            const SizedBox(height: 8),
            SettingsTile(
              icon: Icons.logout_rounded,
              title: 'Log Out',
              subtitle: 'Sign out of this session',
              theme: theme,
              onTap: () => _showLogoutConfirmation(context, ref),
            ),
            const SizedBox(height: 48),
            Center(
              child: Text(
                'Days Together 0.1.0',
                style: AppTypography.captionMono(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
