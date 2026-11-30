import 'package:days_together/app/theme/theme_manager.dart';
import 'dart:async';
import 'package:days_together/core/ui/material.dart';
import 'package:go_router/go_router.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:intl/intl.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/shared/widgets/date_stamp.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/features/relationship/workspace_state.dart';
import 'package:days_together/core/utils/date_helper.dart';

class DetailedDaysCounter extends StatefulWidget {
  final WorkspaceState workspace;
  final LoveStoryTheme theme;

  const DetailedDaysCounter({
    super.key,
    required this.workspace,
    required this.theme,
  });

  @override
  State<DetailedDaysCounter> createState() => _DetailedDaysCounterState();
}

class _DetailedDaysCounterState extends State<DetailedDaysCounter> {
  late Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final age = DateHelper.relationshipPreciseAge(
      workspace.startDate,
      workspace.startTime,
    );
    final totalDays = DateHelper.relationshipTotalDays(workspace.startDate);
    final startDate = workspace.startDate ?? DateTime.now();

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () {
            // The custom fade+slide transition moved to app_router.dart's
            // Routes.duration route (a CustomTransitionPage), so it still
            // applies here even though this call site no longer specifies it.
            context.push(Routes.duration);
          },
          borderRadius: BorderRadius.circular(16),
          child: GlassContainer(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            borderRadius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The signature: the day it started, set as a postmark.
                DateStamp(
                  label: 'Since ${DateFormat('d MMM yyyy').format(startDate)}',
                  theme: widget.theme,
                ),
                const SizedBox(height: 16),
                // The screen's one bright element: the count itself, solid
                // accent, tweening up once on first build.
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: totalDays.toDouble()),
                  duration: const Duration(milliseconds: 1200),
                  curve: LoveStoryMotion.easeOut,
                  builder: (context, value, child) {
                    return Text(
                      NumberFormat('#,###').format(value.toInt()),
                      style: AppTypography.display(
                        fontSize: 72,
                        fontWeight: FontWeight.w400,
                        height: 1.0,
                        color: widget.theme.accentTextColor,
                      ).copyWith(letterSpacing: -1.5),
                    );
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  'days together',
                  style: AppTypography.heading(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: widget.theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 20),
                // The precise age, ticking: figures in mono on one hairline.
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: widget.theme.textColor.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildAnimatedUnit('yr', age['years'] ?? 0),
                      _buildAnimatedUnit('mo', age['months'] ?? 0),
                      _buildAnimatedUnit('day', age['days'] ?? 0),
                      _buildAnimatedUnit('hr', age['hours'] ?? 0),
                      _buildAnimatedUnit('min', age['minutes'] ?? 0),
                      _buildLiveUnit('sec', age['seconds'] ?? 0),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _unit(String label, String value) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: AppTypography.captionMono(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: widget.theme.textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.caption(
              fontSize: 12,
              color: widget.theme.secondaryTextColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedUnit(String label, int endValue) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: endValue.toDouble()),
      duration: const Duration(milliseconds: 1200),
      curve: LoveStoryMotion.easeOut,
      builder: (context, value, _) => _unit(label, value.toInt().toString()),
    );
  }

  Widget _buildLiveUnit(String label, int val) =>
      _unit(label, val.toString().padLeft(2, '0'));
}
