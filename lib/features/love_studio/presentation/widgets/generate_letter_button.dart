import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The "Write Love Letter" button on [AILoveLetterScreen]. Extracted from
/// its `_buildActionButtons` method (Migration audit item 6).
class GenerateLetterButton extends StatelessWidget {
  const GenerateLetterButton({
    super.key,
    required this.onPressed,
    required this.theme,
  });

  final VoidCallback onPressed;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(Icons.edit_outlined, color: theme.onAccentColor, size: 18),
          label: Text(
            'Write Love Letter',
            style: AppTypography.button(
              color: theme.onAccentColor,
              fontSize: 15,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.accentColor,
            foregroundColor: theme.onAccentColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
    );
  }
}
