import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/shell/widgets/nav_item.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The margin between the floating nav bar and the bottom of the screen,
/// accounting for the device's safe-area inset. Shared with
/// [LoveStoryScreenState]'s own `AnimatedFabLocation` offset calculation,
/// which needs the same value to keep the FAB aligned with this bar.
double floatingBarMarginBottom(BuildContext context) =>
    16.0 + MediaQuery.of(context).padding.bottom;

/// The floating bottom navigation bar on [LoveStoryScreen], with an optional
/// scrubber row (the timeline tab's date scrubber) that slides in above
/// the tab icons. Extracted from [LoveStoryScreenState]'s
/// `_buildUnifiedFloatingBar` (Migration audit item 6) -- [scrubberRow] is
/// computed by the screen itself (it needs the `GlobalKey<TimelineTabState>`
/// that only the screen holds) and passed straight through.
class UnifiedFloatingBar extends StatelessWidget {
  const UnifiedFloatingBar({
    super.key,
    required this.currentIndex,
    required this.onIndexSelected,
    required this.scrubberRow,
    required this.theme,
  });

  final int currentIndex;
  final ValueChanged<int> onIndexSelected;
  final Widget? scrubberRow;
  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    final double marginBot = floatingBarMarginBottom(context);

    final isLight = theme.isDark == false;
    final hairline = theme.textColor.withValues(alpha: 0.08);

    final showScrubber = currentIndex == 1 && scrubberRow != null;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 0, 16, marginBot),
      child: AnimatedContainer(
        duration: theme.motion.normal,
        curve: LoveStoryMotion.easeOut,
        // A solid raised surface, one step above the page, with a hairline.
        // The only shadow is a small neutral one so the bar reads as
        // floating over scrolling content.
        decoration: BoxDecoration(
          color: theme.primaryColor,
          borderRadius: BorderRadius.circular(showScrubber ? 16 : 20),
          border: Border.all(color: hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isLight ? 0.06 : 0.24),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRect(
              child: AnimatedAlign(
                alignment: Alignment.topCenter,
                heightFactor: showScrubber ? 1.0 : 0.0,
                duration: theme.motion.normal,
                curve: LoveStoryMotion.easeOut,
                child: AnimatedOpacity(
                  opacity: showScrubber ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: LoveStoryMotion.easeOut,
                  child: scrubberRow ?? const SizedBox(height: 78),
                ),
              ),
            ),
            SizedBox(
              height: 64,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  NavItem(
                    label: 'Home',
                    activeIcon: Icons.home_rounded,
                    inactiveIcon: Icons.home_outlined,
                    isSelected: currentIndex == 0,
                    theme: theme,
                    onTap: () => onIndexSelected(0),
                  ),
                  NavItem(
                    label: 'Timeline',
                    activeIcon: Icons.photo_library_rounded,
                    inactiveIcon: Icons.photo_library_outlined,
                    isSelected: currentIndex == 1,
                    theme: theme,
                    onTap: () => onIndexSelected(1),
                  ),
                  NavItem(
                    label: 'Together',
                    activeIcon: Icons.favorite_rounded,
                    inactiveIcon: Icons.favorite_outline_rounded,
                    isSelected: currentIndex == 2,
                    theme: theme,
                    onTap: () => onIndexSelected(2),
                  ),
                  NavItem(
                    label: 'Studio',
                    activeIcon: Icons.palette_rounded,
                    inactiveIcon: Icons.palette_outlined,
                    isSelected: currentIndex == 3,
                    theme: theme,
                    onTap: () => onIndexSelected(3),
                  ),
                  NavItem(
                    label: 'Settings',
                    activeIcon: Icons.person_rounded,
                    inactiveIcon: Icons.person_outline_rounded,
                    isSelected: currentIndex == 4,
                    theme: theme,
                    onTap: () => onIndexSelected(4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
