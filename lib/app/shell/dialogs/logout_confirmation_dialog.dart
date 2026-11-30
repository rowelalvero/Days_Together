import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The "are you sure you want to log out" confirmation on [SettingsTab].
/// Extracted from its `_showLogoutConfirmation` (Migration audit item 6)
/// -- the actual `logout()` call stays on the tab, since it's a state
/// mutation, not rendering.
///
/// Shown directly as a `showDialog` builder, matching this app's other
/// dialogs -- no `.show()` static helper.
class LogoutConfirmationDialog extends StatelessWidget {
  const LogoutConfirmationDialog({
    super.key,
    required this.theme,
    required this.onConfirm,
  });

  final LoveStoryTheme theme;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: theme.primaryColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Log out of Days Together?',
        style: AppTypography.heading(fontSize: 20, color: theme.textColor),
      ),
      content: Text(
        'You\'ll be signed out on this device. Your memories stay safe in your shared account and come back when you sign in again.',
        style: AppTypography.body(
          color: theme.secondaryTextColor,
          fontSize: 14,
          height: 1.5,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Keep Logged In',
            style: AppTypography.body(
              color: theme.secondaryTextColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context); // close dialog
            onConfirm();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: LoveStorySemantic.errorFill,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            'Log Out',
            style: AppTypography.button(color: Colors.white),
          ),
        ),
      ],
    );
  }
}
