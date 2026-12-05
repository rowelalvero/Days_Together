import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';

/// The "Log In" / "Sign Up" segmented control on [AuthScreen]. Extracted
/// from the screen's `build()` (Migration audit item 6).
class AuthModeToggle extends StatelessWidget {
  const AuthModeToggle({
    super.key,
    required this.isSignUp,
    required this.theme,
    required this.onChanged,
  });

  final bool isSignUp;
  final LoveStoryTheme theme;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: true,
                selected: !isSignUp,
                child: PressableOpacity(
                  onTap: () => onChanged(false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      color: !isSignUp ? theme.accentColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Log In',
                      style: AppTypography.button(
                        color: !isSignUp
                            ? theme.onAccentColor
                            : theme.secondaryTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: true,
                selected: isSignUp,
                child: PressableOpacity(
                  onTap: () => onChanged(true),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      color: isSignUp ? theme.accentColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Sign Up',
                      style: AppTypography.button(
                        color: isSignUp
                            ? theme.onAccentColor
                            : theme.secondaryTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
