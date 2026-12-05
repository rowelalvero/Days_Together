import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// The quiet chrome shared by the dashboard's feature cards and rows.
///
/// The dashboard keeps its colour for two moments -- the days count and the
/// mood chart -- so everything here is neutral: a line icon and a chevron in
/// the secondary text colour, a medium-weight title, and meta in mono. The
/// whole card or row is the tap target; there is no separate call to action.

const double _iconSize = 18;
const double _iconBox = 24;

/// Header for a dashboard card that shows content (scrapbook preview, mood,
/// mood chart): icon, title, optional mono [meta] and a chevron.
class DashboardCardHeader extends StatelessWidget {
  const DashboardCardHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.theme,
    this.meta,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final LoveStoryTheme theme;
  final String? meta;

  /// Shown in place of [meta], for a legend or similar small content.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: _iconBox,
          child: Icon(icon, size: _iconSize, color: theme.secondaryTextColor),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.title(fontSize: 16, color: theme.textColor),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        if (trailing == null && meta != null) ...[
          const SizedBox(width: 8),
          DashboardMeta(meta!, theme: theme),
        ],
        const SizedBox(width: 4),
        Icon(
          Icons.chevron_right_rounded,
          size: _iconSize,
          color: theme.secondaryTextColor,
        ),
      ],
    );
  }
}

/// A content card on the dashboard: [DashboardCardHeader] over [child], the
/// whole surface tappable.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    required this.header,
    required this.child,
    required this.onTap,
  });

  final DashboardCardHeader header;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: GlassContainer(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            borderRadius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [header, const SizedBox(height: 16), child],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small mono meta text: a count, a date, a relative time.
class DashboardMeta extends StatelessWidget {
  const DashboardMeta(this.text, {super.key, required this.theme});

  final String text;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: AppTypography.captionMono(
        fontSize: 12,
        color: theme.secondaryTextColor,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }
}

/// One feature summarised in a line: icon, title, one line of live content
/// ([detail]), optional mono [meta] and a chevron. Lives in a
/// [DashboardRowGroup].
class DashboardRow extends StatelessWidget {
  const DashboardRow({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.theme,
    required this.onTap,
    this.meta,
    this.below,
  });

  final IconData icon;
  final String title;
  final String detail;
  final String? meta;
  final LoveStoryTheme theme;
  final VoidCallback onTap;

  /// Optional extra line under [detail], e.g. a thin progress bar.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: SizedBox(
                    width: _iconBox,
                    child: Icon(
                      icon,
                      size: _iconSize,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title(
                                fontSize: 15,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          if (meta != null) ...[
                            const SizedBox(width: 8),
                            DashboardMeta(meta!, theme: theme),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(
                          fontSize: 13,
                          color: theme.secondaryTextColor,
                          height: 1.4,
                        ),
                      ),
                      if (below != null) ...[const SizedBox(height: 8), below!],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: _iconSize,
                  color: theme.secondaryTextColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A run of [DashboardRow]s on one surface, split by hairlines that start
/// under the titles so the icons read as one column.
class DashboardRowGroup extends StatelessWidget {
  const DashboardRowGroup({
    super.key,
    required this.children,
    required this.theme,
  });

  final List<Widget> children;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 20 + _iconBox + 12),
            child: Container(
              height: 1,
              color: theme.textColor.withValues(alpha: 0.08),
            ),
          ),
        );
      }
      rows.add(children[i]);
    }
    return GlassContainer(
      width: double.infinity,
      padding: EdgeInsets.zero,
      borderRadius: 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(children: rows),
      ),
    );
  }
}
