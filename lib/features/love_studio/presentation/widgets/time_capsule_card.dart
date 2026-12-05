import 'package:days_together/core/ui/material.dart';
import 'package:intl/intl.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/love_studio/domain/entities/time_capsule_model.dart';

/// One card in [TimeCapsuleScreen]'s ready/sealed/opened sections --
/// status icon, message or "Time Capsule" placeholder, unlock/opened date,
/// and the open/delete actions (including the delete confirm dialog).
/// Extracted from the screen's `_buildCapsuleCard` (Migration audit item
/// 6).
class TimeCapsuleCard extends StatelessWidget {
  const TimeCapsuleCard({
    super.key,
    required this.capsule,
    required this.theme,
    required this.isOpenable,
    required this.onOpen,
    required this.onDelete,
    this.askAuthorName,
  });

  final TimeCapsule capsule;
  final LoveStoryTheme theme;
  final bool isOpenable;
  final VoidCallback onOpen;

  /// Deletes the capsule -- or, with [askAuthorName], asks its author to.
  final VoidCallback onDelete;

  /// The partner who sealed this capsule, when it isn't the user's own:
  /// only they can delete it, so Delete asks them to.
  final String? askAuthorName;

  Future<void> _confirmDelete(BuildContext context) async {
    final author = askAuthorName;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.primaryColor,
        title: Text(
          author == null ? 'Delete Time Capsule?' : 'Ask $author to delete it?',
          style: AppTypography.title(color: theme.textColor),
        ),
        content: Text(
          author == null
              ? 'Are you sure you want to delete this time capsule? Its contents will be permanently lost.'
              : '$author sealed this capsule, so it’s deleted only once they approve.',
          style: AppTypography.body(
            color: theme.textColor.withValues(alpha: 0.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: AppTypography.button(
                color: theme.textColor.withValues(alpha: 0.7),
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              author == null ? 'Delete' : 'Ask',
              style: AppTypography.button(color: theme.accentTextColor),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedOpenDate = DateFormat(
      'MMMM dd, yyyy',
    ).format(capsule.openDate);
    final daysLeft = capsule.openDate.difference(DateTime.now()).inDays;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOpenable
              ? theme.accentColor.withValues(alpha: 0.48)
              : theme.textColor.withValues(alpha: 0.08),
        ),
      ),
      // Its own Material: the decoration above would otherwise hide the
      // ripple (no tap feedback), which Flutter now also asserts on.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              capsule.isOpened
                  ? Icons.drafts_rounded
                  : (isOpenable ? Icons.lock_open_rounded : Icons.lock_rounded),
              color: isOpenable && !capsule.isOpened
                  ? theme.accentColor
                  : theme.secondaryTextColor,
              size: 18,
            ),
          ),
          title: Text(
            capsule.isOpened ? capsule.message : 'Time Capsule',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: capsule.isOpened
                ? AppTypography.lora(
                    color: theme.textColor,
                    fontWeight: FontWeight.w600,
                  )
                : AppTypography.body(
                    color: theme.textColor,
                    fontWeight: FontWeight.w600,
                  ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              capsule.isOpened
                  ? 'Opened: $formattedOpenDate'
                  : (isOpenable
                        ? 'You can open it now'
                        : 'Unlocks: $formattedOpenDate ($daysLeft days)'),
              style: AppTypography.bodyMedium(
                color: isOpenable
                    ? theme.accentTextColor
                    : theme.secondaryTextColor,
                fontSize: 12,
              ),
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOpenable || capsule.isOpened)
                IconButton(
                  tooltip: 'Open capsule',
                  icon: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: theme.textColor.withValues(alpha: 0.7),
                    size: 16,
                  ),
                  onPressed: onOpen,
                )
              else
                Icon(
                  Icons.timer_outlined,
                  color: theme.textColor.withValues(alpha: 0.38),
                  size: 18,
                ),
              IconButton(
                tooltip: askAuthorName == null
                    ? 'Delete capsule'
                    : 'Ask to delete capsule',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.textColor.withValues(alpha: 0.38),
                ),
                onPressed: () => _confirmDelete(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
