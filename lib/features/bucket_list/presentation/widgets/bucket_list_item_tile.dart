import 'package:days_together/core/ui/material.dart';
import 'package:intl/intl.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/bucket_list/domain/entities/bucket_list_model.dart';

import 'package:days_together/shared/widgets/app_checkbox.dart';

/// One row in [BucketListScreen]'s reorderable list -- the completion
/// toggle, title/scheduled-date, and edit/delete/drag actions (including
/// the delete confirm dialog). Extracted from the screen's
/// `_buildListItem` (Migration audit item 6).
class BucketListItemTile extends StatelessWidget {
  const BucketListItemTile({
    super.key,
    required this.item,
    required this.theme,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    this.askAuthorName,
    this.deletionPending = false,
  });

  final BucketListItem item;
  final LoveStoryTheme theme;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  /// Deletes the item -- or, with [askAuthorName], asks its author to.
  final VoidCallback onDelete;

  /// The partner who added this item, when it isn't the user's own: only
  /// they can rename or delete it, so Edit is hidden and Delete asks them.
  final String? askAuthorName;

  /// A request to delete this item is waiting for its author.
  final bool deletionPending;

  Future<void> _confirmDelete(BuildContext context) async {
    final author = askAuthorName;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.primaryColor,
        title: Text(
          author == null ? 'Delete Adventure?' : 'Ask $author to delete it?',
          style: AppTypography.title(color: theme.textColor),
        ),
        content: Text(
          author == null
              ? 'Are you sure you want to remove this dream from your bucket list?'
              : '$author added this, so it’s deleted only once they approve.',
          style: AppTypography.body(
            color: theme.textColor.withValues(alpha: 0.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(
          alpha: item.isCompleted ? 0.02 : 0.05,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.isCompleted
              ? theme.accentColor.withValues(alpha: 0.2)
              : theme.textColor.withValues(alpha: 0.1),
        ),
      ),
      // Its own Material: the decoration above would otherwise hide the
      // ripple (no tap feedback), which Flutter now also asserts on.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: AppCheckbox(
            key: ValueKey('bucket-item-toggle-${item.id}'),
            checked: item.isCompleted,
            onChanged: onToggle,
            label: item.title,
            theme: theme,
            icon: Icons.favorite,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style:
                    AppTypography.body(
                      color: item.isCompleted
                          ? theme.secondaryTextColor
                          : theme.textColor,
                      fontSize: 16,
                      fontWeight: item.isCompleted
                          ? FontWeight.normal
                          : FontWeight.w500,
                    ).copyWith(
                      decoration: item.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
              ),
              if (deletionPending)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Waiting for $askAuthorName to approve deleting',
                    style: AppTypography.caption(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
              if (item.scheduledAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 10,
                        color: theme.accentColor.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${DateFormat('MMM dd, yyyy').format(item.scheduledAt!)}${item.scheduledAt!.hour != 0 || item.scheduledAt!.minute != 0 ? ' at ${DateFormat.jm().format(item.scheduledAt!)}' : ''}',
                        style: AppTypography.caption(
                          fontSize: 11,
                          color: theme.accentColor.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (askAuthorName == null)
                IconButton(
                  tooltip: 'Edit item',
                  icon: Icon(
                    Icons.edit_outlined,
                    color: theme.textColor.withValues(alpha: 0.38),
                  ),
                  onPressed: onEdit,
                ),
              IconButton(
                tooltip: askAuthorName == null
                    ? 'Delete item'
                    : 'Ask to delete',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.textColor.withValues(alpha: 0.38),
                ),
                onPressed: () => _confirmDelete(context),
              ),
              Icon(
                Icons.drag_indicator_rounded,
                color: theme.textColor.withValues(alpha: 0.38),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
