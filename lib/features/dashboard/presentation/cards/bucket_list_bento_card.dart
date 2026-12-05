import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/bucket_list/bucket_list_controller.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';

/// Dashboard row for the bucket list: the next thing to do and how much of
/// the list is done, as a thin progress bar.
class BucketListBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const BucketListBentoCard({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final items = ref.watch(bucketListControllerProvider).items;
        final total = items.length;
        final done = items.where((i) => i.isCompleted).length;
        final next = items.where((i) => !i.isCompleted).firstOrNull;

        final String detail;
        if (total == 0) {
          detail = 'Add the first thing you want to do together';
        } else if (next == null) {
          detail = 'Every item done';
        } else {
          detail = 'Next: ${next.title}';
        }

        return DashboardRow(
          icon: Icons.explore_outlined,
          title: 'Bucket list',
          detail: detail,
          meta: total == 0 ? null : '$done of $total',
          theme: theme,
          onTap: () => context.push(Routes.bucketList),
          below: total == 0
              ? null
              // The meta already reads "X of Y"; the bar's own value would
              // be announced first, as a bare number, before the title.
              : ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: done / total,
                      minHeight: 4,
                      backgroundColor: theme.textColor.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        theme.secondaryTextColor,
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
