import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/theme_manager.dart';

/// One of the three circular deck controls (previous/shuffle/next) at the
/// bottom of [TopicCardsScreen]. Extracted from that screen's
/// `_buildRoundButton` (Migration audit item 6) -- purely a render of its
/// constructor arguments, no state of its own.
///
/// Icon-only, so [label] is its screen-reader name and long-press tooltip.
/// These buttons are also the non-swipe way through the deck, which the
/// card itself only offers as a horizontal drag.
class TopicCardRoundButton extends StatelessWidget {
  const TopicCardRoundButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.theme,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color iconColor;
  final LoveStoryTheme theme;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onPressed,
          excludeFromSemantics: true,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.textColor.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: 26),
          ),
        ),
      ),
    );
  }
}
