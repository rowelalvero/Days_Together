import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/widgets/reduced_motion.dart';
import 'package:days_together/shared/widgets/semantic_tap.dart';

/// A round, animated checkbox: the ring fills and the mark pops in when
/// checked. A labeled checkbox to screen readers ([label] + checked state)
/// with a 48dp target; instant under "reduce motion".
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    super.key,
    required this.checked,
    required this.onChanged,
    required this.label,
    required this.theme,
    this.icon = Icons.check_rounded,
    this.size = 28,
  });

  final bool checked;
  final VoidCallback onChanged;
  final String label;
  final LoveStoryTheme theme;

  /// The mark shown when checked.
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final reduce = prefersReducedMotion(context);
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 220);
    return SemanticTap(
      label: label,
      checked: checked,
      minTapTarget: 48,
      onTap: onChanged,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOut,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: checked ? theme.accentColor : theme.secondaryTextColor,
            width: 2,
          ),
          color: checked
              ? theme.accentColor.withValues(alpha: 0.15)
              : Colors.transparent,
        ),
        // The mark exists only while checked, popping in and out.
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Curves.easeOutBack,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: checked
              ? Icon(
                  icon,
                  key: const ValueKey('checked'),
                  size: size * 0.57,
                  color: theme.accentTextColor,
                )
              : const SizedBox.shrink(key: ValueKey('unchecked')),
        ),
      ),
    );
  }
}
