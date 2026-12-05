import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

/// A list entry that can be swiped right-to-left to delete it, after a
/// confirmation (nothing is removed by an accidental swipe).
///
/// For an entry the partner created, pass [askAuthorName]: the swipe then
/// asks them to delete it instead ([onDelete] sends the request) and the
/// entry stays in the list until they approve.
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
    this.askAuthorName,
  });

  /// The partner who created this entry, when it isn't the user's own: only
  /// they can delete it, so the swipe asks them to.
  final String? askAuthorName;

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
    final author = askAuthorName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.primaryColor,
        title: Text(
          author == null
              ? 'Delete “$itemName”?'
              : 'Ask $author to delete “$itemName”?',
          style: AppTypography.heading(fontSize: 20, color: theme.textColor),
        ),
        content: Text(
          author == null
              ? confirmMessage
              : '$author added this, so it’s deleted only once they approve.',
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
            child: Text(author == null ? 'Delete' : 'Ask'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final asking = askAuthorName != null;
    final label = asking ? 'Ask to delete' : 'Delete';
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: label): () async {
          if (await _confirm(context)) onDelete();
        },
      },
      child: Dismissible(
        key: dismissKey,
        direction: DismissDirection.endToStart,
        // Asking leaves the entry where it is: it goes only on approval.
        confirmDismiss: (_) async {
          final ok = await _confirm(context);
          if (ok && asking) onDelete();
          return ok && !asking;
        },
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
                label,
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
