import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/features/timeline/timeline_controller.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/scrapbook/noteit_controller.dart';
import 'package:days_together/features/love_studio/time_capsule_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:days_together/features/relationship/workspace_controller.dart';

class RelationshipStatistics extends ConsumerWidget {
  final LoveStoryTheme theme;

  const RelationshipStatistics({super.key, required this.theme});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timeline = ref.watch(timelineControllerProvider);
    final bucket = ref.watch(bucketListControllerProvider);
    final noteit = ref.watch(noteitControllerProvider);
    final capsule = ref.watch(timeCapsuleControllerProvider);
    final workspace = ref.watch(workspaceControllerProvider);

    // Whole-timeline counts: items is only the loaded page window.
    final totalMemories = timeline.memoryCount;
    final bucketStats = '${bucket.completedItems}/${bucket.totalItems}';
    final totalNotes = noteit.noteCount; // whole scrapbook, not the page
    // Sourced from timeline photo memories since the Secret Vault was
    // removed; it was previously the vault's item count.
    final totalPhotos = timeline.photoMemoryCount;
    final totalCapsules = capsule.capsules.length;

    // Calculate timeline years from start date
    final startDate = workspace.startDate ?? DateTime.now();
    final daysDiff = DateTime.now().difference(startDate).inDays;
    final timelineYears = (daysDiff / 365.25).toStringAsFixed(1);

    final stats = [
      _StatItem(label: 'Memories', value: '$totalMemories'),
      _StatItem(label: 'Photos', value: '$totalPhotos'),
      _StatItem(label: 'Years together', value: timelineYears),
      _StatItem(label: 'Bucket list done', value: bucketStats),
      _StatItem(label: 'Time capsules', value: '$totalCapsules'),
      _StatItem(label: 'Scrapbook pages', value: '$totalNotes'),
    ];

    final figureStyle = AppTypography.bodyMono(
      fontSize: 24,
      fontWeight: FontWeight.w400,
      color: theme.textColor,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    Widget figure(_StatItem item) {
      final numeric = double.tryParse(item.value);
      final text = numeric == null
          ? Text(item.value, style: figureStyle)
          // One count-up for the whole card, on the shared curve.
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: numeric),
              duration: const Duration(milliseconds: 900),
              curve: LoveStoryMotion.easeOut,
              builder: (context, value, _) => Text(
                item.value.contains('.')
                    ? value.toStringAsFixed(1)
                    : value.toInt().toString(),
                style: figureStyle,
              ),
            );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          const SizedBox(height: 4),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
        ],
      );
    }

    final hairline = theme.textColor.withValues(alpha: 0.08);
    final rows = <Widget>[];
    for (var i = 0; i < stats.length; i += 2) {
      rows.add(
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: i == 0 ? null : Border(top: BorderSide(color: hairline)),
          ),
          child: Row(
            children: [
              Expanded(child: figure(stats[i])),
              const SizedBox(width: 16),
              Expanded(child: figure(stats[i + 1])),
            ],
          ),
        ),
      );
    }

    return GlassContainer(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Together in numbers',
            style: AppTypography.title(fontSize: 16, color: theme.textColor),
          ),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
  }
}

class _StatItem {
  final String label;
  final String value;

  const _StatItem({required this.label, required this.value});
}
