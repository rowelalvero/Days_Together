import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/bucket_list/bucket_list_state.dart';
import 'package:days_together/features/bucket_list/domain/entities/bucket_list_model.dart';
import 'package:days_together/features/bucket_list/presentation/widgets/bucket_list_item_tile.dart';
import 'package:days_together/shared/widgets/pull_to_refresh.dart';
import 'package:days_together/shared/widgets/swipe_to_delete.dart';

/// The drag-to-reorder list of adventures on [BucketListScreen]. Extracted
/// from its `_buildListView` (Migration audit item 6).
class BucketListReorderableView extends StatelessWidget {
  const BucketListReorderableView({
    super.key,
    required this.state,
    required this.notifier,
    required this.theme,
    required this.onToggleItem,
    required this.onEditItem,
  });

  final BucketListState state;
  final BucketListController notifier;
  final LoveStoryTheme theme;
  final ValueChanged<BucketListItem> onToggleItem;
  final ValueChanged<BucketListItem> onEditItem;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(canvasColor: Colors.transparent),
      // Pull down to re-sync with the partner's changes.
      child: PullToRefresh(
        theme: theme,
        onRefresh: notifier.syncInitialData,
        child: ReorderableListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: state.items.length,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          onReorderItem: notifier.reorderItems,
          itemBuilder: (context, index) {
            final item = state.items[index];
            // Swipe left to delete (confirmed). The reorderable list needs
            // its key on this outermost child.
            return SwipeToDelete(
              key: ValueKey(item.id),
              dismissKey: ValueKey('dismiss-${item.id}'),
              itemName: item.title,
              theme: theme,
              onDelete: () => notifier.deleteItem(item.id),
              child: BucketListItemTile(
                item: item,
                theme: theme,
                onToggle: () => onToggleItem(item),
                onEdit: () => onEditItem(item),
                onDelete: () => notifier.deleteItem(item.id),
              ),
            );
          },
        ),
      ),
    );
  }
}
