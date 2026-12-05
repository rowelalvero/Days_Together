import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';

/// Pull down on a list to re-sync it from the server, in the theme's colors.
///
/// The [child] must be a scrollable that can always be pulled, even when its
/// content is short: give it [AlwaysScrollableScrollPhysics].
class PullToRefresh extends StatelessWidget {
  const PullToRefresh({
    super.key,
    required this.onRefresh,
    required this.theme,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final LoveStoryTheme theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: theme.accentColor,
      backgroundColor: theme.primaryColor,
      semanticsLabel: 'Pull to refresh',
      child: child,
    );
  }
}
