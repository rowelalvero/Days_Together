import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The "Complete Setup" submit button on [AvatarCreationScreen]. Extracted
/// from its inline `build()` (Migration audit item 6).
class CompleteSetupButton extends StatelessWidget {
  const CompleteSetupButton({
    super.key,
    required this.isSaving,
    required this.onPressed,
    required this.theme,
  });

  final bool isSaving;
  final VoidCallback? onPressed;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: isSaving ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.accentColor,
          foregroundColor: theme.onAccentColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: isSaving
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: theme.onAccentColor,
                  strokeWidth: 2,
                ),
              )
            : Text(
                'Complete Setup',
                style: AppTypography.button(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: theme.onAccentColor,
                ),
              ),
      ),
    );
  }
}
