import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';
import 'package:days_together/shared/widgets/reduced_motion.dart';

/// A pill button whose action changes with state (Love Tap → Tapped →
/// Connected): on each change the icon swaps first and the label follows a
/// beat later, each sliding up into place -- a small cascade.
///
/// Keyed on [label], so a change of label is a change of action. Instant
/// under "reduce motion". [onPressed] null shows the action as done/inactive.
class ActionSwapButton extends StatelessWidget {
  const ActionSwapButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.background,
    required this.foreground,
    required this.iconColor,
    this.semanticLabel,
    this.border,
  });

  /// Optional outline (e.g. a pulsing ring for a "live" state).
  final BoxBorder? border;

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final Color iconColor;

  /// What a screen reader says; defaults to [label].
  final String? semanticLabel;

  static Widget _cascade(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.6),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduce = prefersReducedMotion(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: semanticLabel ?? label,
        child: PressableOpacity(
          onTap: onPressed,
          behavior: HitTestBehavior.opaque,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(20),
                  border: border,
                ),
                child: ExcludeSemantics(
                  child: ClipRect(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedSwitcher(
                          duration: reduce
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          transitionBuilder: _cascade,
                          child: Icon(
                            icon,
                            key: ValueKey(icon),
                            size: 15,
                            color: iconColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnimatedSwitcher(
                          duration: reduce
                              ? Duration.zero
                              : const Duration(milliseconds: 360),
                          // The label lags the icon: the cascade.
                          switchInCurve: const Interval(
                            0.35,
                            1,
                            curve: Curves.easeOut,
                          ),
                          transitionBuilder: _cascade,
                          child: Text(
                            label,
                            key: ValueKey(label),
                            style: AppTypography.caption(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: foreground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
