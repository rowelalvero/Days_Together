import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The "Sign In" / "Create Account" button on [AuthScreen]. Extracted
/// from the screen's `build()` (Migration audit item 6).
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.isLoading,
    required this.isSignUp,
    required this.onPressed,
    required this.theme,
  });

  final bool isLoading;
  final bool isSignUp;
  final VoidCallback onPressed;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.accentColor,
          foregroundColor: theme.onAccentColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    theme.onAccentColor,
                  ),
                ),
              )
            : Text(
                isSignUp ? 'Create Account' : 'Sign In',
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
