import 'package:days_together/app/theme/theme_manager.dart';
import 'dart:async';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/features/timeline/timeline_state.dart';
import 'package:days_together/features/bucket_list/bucket_list_state.dart';
import 'package:days_together/features/relationship/workspace_state.dart';
import 'package:days_together/features/relationship/profile_state.dart';
import 'package:days_together/features/relationship/presence_state.dart';
import 'package:days_together/core/utils/date_helper.dart';

class InsightsBanner extends StatefulWidget {
  final TimelineState timelineProvider;
  final BucketListState bucketProvider;
  final WorkspaceState workspace;
  final ProfileState profile;
  final PresenceState presence;
  final LoveStoryTheme theme;

  const InsightsBanner({
    super.key,
    required this.timelineProvider,
    required this.bucketProvider,
    required this.workspace,
    required this.profile,
    required this.presence,
    required this.theme,
  });

  @override
  State<InsightsBanner> createState() => _InsightsBannerState();
}

class _InsightsBannerState extends State<InsightsBanner> {
  int _index = 0;
  Timer? _timer;
  List<String> _insights = [];

  @override
  void initState() {
    super.initState();
    _generateInsights();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted && _insights.isNotEmpty) {
        setState(() {
          _index = (_index + 1) % _insights.length;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant InsightsBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    _generateInsights();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _generateInsights() {
    // Whole timeline, not the loaded page window.
    final memCount = widget.timelineProvider.memoryCount;
    final bucketPercent = widget.bucketProvider.progress * 100;
    final years = DateHelper.relationshipPreciseAge(
      widget.workspace.startDate,
      widget.workspace.startTime,
    )['years']!;
    final partnerName = widget.profile.partnerName ?? 'Partner';
    final isOnline = widget.presence.isPartnerOnline;

    final bucketTotal = widget.bucketProvider.totalItems;

    // Each line states something true about this couple: no "0% of your
    // bucket list" for an empty list, no "0 years" in the first year.
    _insights = [
      if (memCount == 0)
        'Your first memory starts the timeline'
      else
        '$memCount ${memCount == 1 ? 'memory' : 'memories'} saved together',
      if (years > 0) '$years ${years == 1 ? 'year' : 'years'} on your timeline',
      if (bucketTotal == 0)
        'Add the first thing you want to do together'
      else
        '${bucketPercent.toStringAsFixed(0)}% of your bucket list done',
      if (isOnline)
        '$partnerName is in the app now'
      else
        'Topic Cards make a good late-night chat',
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_insights.isEmpty) return const SizedBox.shrink();

    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderRadius: 16,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: widget.theme.textColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.insights_rounded,
              color: widget.theme.secondaryTextColor,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Relationship insights',
                  style: AppTypography.caption(
                    fontSize: 12,
                    color: widget.theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    _insights[_index],
                    key: ValueKey(_insights[_index]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyLarge(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: widget.theme.textColor.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Previous insight',
            icon: Icon(
              Icons.chevron_left_rounded,
              color: widget.theme.textColor.withValues(alpha: 0.3),
              size: 18,
            ),
            onPressed: () {
              setState(() {
                _index = (_index - 1 + _insights.length) % _insights.length;
              });
            },
          ),
          IconButton(
            tooltip: 'Next insight',
            icon: Icon(
              Icons.chevron_right_rounded,
              color: widget.theme.textColor.withValues(alpha: 0.3),
              size: 18,
            ),
            onPressed: () {
              setState(() {
                _index = (_index + 1) % _insights.length;
              });
            },
          ),
        ],
      ),
    );
  }
}
