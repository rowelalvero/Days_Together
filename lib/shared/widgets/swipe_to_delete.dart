import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

/// A list entry that can be swiped right-to-left to delete it, after a
/// confirmation (nothing is removed by an accidental swipe).
///
/// Swipe-only actions are invisible to screen readers, so the same delete is
/// also offered as a "Delete" custom semantics action.
class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete({
    super.key,
    required this.dismissKey,
    required this.itemName,
    required this.onDelete,
    required this.theme,
    required this.child,
    this.confirmMessage = 'This removes it for both of you.',
  });

  /// Body of the confirmation dialog.
  final String confirmMessage;

  /// Unique per entry (e.g. `ValueKey('dismiss-<id>')`).
  final Key dismissKey;

  /// Shown in the confirmation ("Delete “Visit Kyoto”?").
  final String itemName;
  final VoidCallback onDelete;
  final LoveStoryTheme theme;
  final Widget child;

  Future<bool> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.primaryColor,
        title: Text(
          'Delete “$itemName”?',
          style: AppTypography.heading(fontSize: 20, color: theme.textColor),
        ),
        content: Text(
          confirmMessage,
          style: AppTypography.body(color: theme.secondaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: theme.textColor),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: theme.errorTextColor),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: 'Delete'): () async {
          if (await _confirm(context)) onDelete();
        },
      },
      child: Dismissible(
        key: dismissKey,
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => _confirm(context),
        onDismissed: (_) => onDelete(),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: LoveStorySemantic.errorFill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.delete_outline_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                'Delete',
                style: AppTypography.body(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}
