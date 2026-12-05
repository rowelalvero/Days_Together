import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/bucket_list/bucket_list_state.dart';
import 'package:days_together/features/bucket_list/domain/entities/bucket_list_model.dart';
import 'package:days_together/features/bucket_list/presentation/widgets/bucket_list_item_tile.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_controller.dart';
import 'package:days_together/features/deletion_requests/deletion_requests_state.dart';
import 'package:days_together/features/relationship/profile_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/shared/widgets/pull_to_refresh.dart';
import 'package:days_together/shared/widgets/swipe_to_delete.dart';

/// The drag-to-reorder list of adventures on [BucketListScreen]. Extracted
/// from its `_buildListView` (Migration audit item 6).
class BucketListReorderableView extends ConsumerWidget {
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

  /// Asks the partner to delete their [item], and says how it went.
  Future<void> _askToDelete(
    BuildContext context,
    WidgetRef ref,
    BucketListItem item,
    String partnerName,
  ) async {
    final result = await ref
        .read(deletionRequestsControllerProvider.notifier)
        .request(DeletableKind.bucketListItem, item.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(result.message(partnerName))));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(sessionControllerProvider).userId;
    final partnerName =
        ref.watch(profileControllerProvider).partnerName ?? 'Your partner';
    final requests = ref.watch(deletionRequestsControllerProvider);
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
            // Only its author deletes an item; the partner asks them to.
            final askAuthor = item.isPartners(userId) ? partnerName : null;
            void delete() => askAuthor == null
                ? notifier.deleteItem(item.id)
                : _askToDelete(context, ref, item, partnerName);
            // Swipe left to delete (confirmed). The reorderable list needs
            // its key on this outermost child.
            return SwipeToDelete(
              key: ValueKey(item.id),
              dismissKey: ValueKey('dismiss-${item.id}'),
              itemName: item.title,
              theme: theme,
              askAuthorName: askAuthor,
              onDelete: delete,
              child: BucketListItemTile(
                item: item,
                theme: theme,
                onToggle: () => onToggleItem(item),
                onEdit: () => onEditItem(item),
                onDelete: delete,
                askAuthorName: askAuthor,
                deletionPending:
                    askAuthor != null &&
                    requests.isPending(DeletableKind.bucketListItem, item.id),
              ),
            );
          },
        ),
      ),
    );
  }
}
