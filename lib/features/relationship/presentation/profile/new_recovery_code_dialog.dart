import 'package:days_together/core/ui/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ConsumerState, ConsumerStatefulWidget;

import 'package:days_together/features/relationship/workspace_controller.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// Shows the freshly-regenerated recovery code once, requiring the user to
/// check a confirmation box before continuing (which clears the code from
/// state -- it is never shown again). Extracted out of
/// `RelationshipProfileScreen._showNewRecoveryCodeDialog` (per
/// `god-file-decomposition.md` item 5: this file is not a real
/// architectural problem, but its dialog bodies were verbosely inlined
/// rather than extracted -- opportunistic, low-priority readability work).
class NewRecoveryCodeDialog extends ConsumerStatefulWidget {
  const NewRecoveryCodeDialog({
    super.key,
    required this.theme,
    required this.recoveryCode,
  });

  final LoveStoryTheme theme;

  /// The code returned by the regenerate RPC. Passed in rather than read
  /// from `workspaceControllerProvider`: that state is filled by
  /// `_CoupleSessionBridge`'s post-frame push, which lands after this dialog
  /// has built -- reading it here showed an em dash in place of a code the
  /// server had already rotated in.
  final String recoveryCode;

  static void show(
    BuildContext context,
    LoveStoryTheme theme, {
    required String recoveryCode,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false, // Force them to save and check the box
      builder: (context) =>
          NewRecoveryCodeDialog(theme: theme, recoveryCode: recoveryCode),
    );
  }

  @override
  ConsumerState<NewRecoveryCodeDialog> createState() =>
      _NewRecoveryCodeDialogState();
}

class _NewRecoveryCodeDialogState extends ConsumerState<NewRecoveryCodeDialog> {
  bool _saved = false;

  String get _recoveryCode => widget.recoveryCode;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassContainer(
        sheet: true,
        borderRadius: 16,
        padding: const EdgeInsets.all(28),
        opacity: theme.isDark ? 0.1 : 0.85,
        gradient: theme.isDark
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.95),
                  Colors.white.withValues(alpha: 0.85),
                ],
              ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                'Your New Recovery Code',
                style: AppTypography.heading(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.textColor.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: theme.textColor.withValues(alpha: 0.15),
                ),
              ),
              child: Center(
                child: SelectableText(
                  _recoveryCode,
                  style: AppTypography.body(
                    color: theme.accentTextColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'This code will not be shown again',
                style: AppTypography.caption(
                  color: theme.errorTextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _recoveryCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Recovery code copied')),
                  );
                },
                icon: Icon(
                  Icons.copy_rounded,
                  color: theme.textColor,
                  size: 16,
                ),
                label: Text(
                  'Copy Code',
                  style: AppTypography.body(
                    color: theme.textColor,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Checkbox(
                  value: _saved,
                  onChanged: (val) => setState(() => _saved = val ?? false),
                  activeColor: theme.accentColor,
                ),
                Expanded(
                  child: Text(
                    'I have saved my recovery code securely.',
                    style: AppTypography.body(
                      color: theme.textColor,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saved
                    ? () {
                        ref
                            .read(workspaceControllerProvider.notifier)
                            .clearRecoveryCode();
                        Navigator.pop(context);
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.accentColor,
                  foregroundColor: theme.onAccentColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Continue',
                  style: AppTypography.button(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
