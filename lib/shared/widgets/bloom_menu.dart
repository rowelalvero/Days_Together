import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/widgets/reduced_motion.dart';

/// One action in a [BloomMenu].
class BloomMenuAction {
  const BloomMenuAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
}

/// An expandable floating action button: tap it and the [actions] bloom
/// upward as labeled buttons; tap again (or Back, or an action) to fold them.
///
/// Every action is a real button with its label as tooltip and screen-reader
/// name. With the OS "reduce motion" setting on, it opens without animation.
class BloomMenu extends StatefulWidget {
  const BloomMenu({
    super.key,
    required this.actions,
    required this.theme,
    this.tooltip = 'Quick actions',
  });

  final List<BloomMenuAction> actions;
  final LoveStoryTheme theme;
  final String tooltip;

  @override
  State<BloomMenu> createState() => _BloomMenuState();
}

class _BloomMenuState extends State<BloomMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  bool _open = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setOpen(bool open) {
    setState(() => _open = open);
    final reduce = prefersReducedMotion(context);
    if (open) {
      reduce ? _controller.value = 1 : _controller.forward();
    } else {
      reduce ? _controller.value = 0 : _controller.reverse();
    }
  }

  void _run(BloomMenuAction action) {
    _setOpen(false);
    action.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final count = widget.actions.length;
    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _open) _setOpen(false);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Nearest action first to bloom, farthest last.
          for (var i = 0; i < count; i++)
            _BloomItem(
              animation: CurvedAnimation(
                parent: _controller,
                curve: Interval(
                  (count - 1 - i) / (count + 2),
                  1,
                  curve: Curves.easeOutBack,
                ),
              ),
              visible: _open,
              action: widget.actions[i],
              theme: theme,
              onTap: () => _run(widget.actions[i]),
            ),
          FloatingActionButton(
            heroTag: null,
            tooltip: _open
                ? 'Close ${widget.tooltip.toLowerCase()}'
                : widget.tooltip,
            onPressed: () => _setOpen(!_open),
            backgroundColor: theme.accentColor,
            elevation: 2,
            highlightElevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: RotationTransition(
              turns: Tween<double>(begin: 0, end: 0.125).animate(_controller),
              child: Icon(Icons.add, color: theme.onAccentColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _BloomItem extends StatelessWidget {
  const _BloomItem({
    required this.animation,
    required this.visible,
    required this.action,
    required this.theme,
    required this.onTap,
  });

  final Animation<double> animation;
  final bool visible;
  final BloomMenuAction action;
  final LoveStoryTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value.clamp(0.0, 1.0);
        if (t == 0 && !visible) return const SizedBox.shrink();
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: Transform.scale(
              scale: 0.6 + 0.4 * animation.value,
              alignment: Alignment.centerRight,
              child: child,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12, right: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: theme.primaryColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.textColor.withValues(alpha: 0.08),
                  ),
                ),
                child: Text(
                  action.label,
                  style: AppTypography.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FloatingActionButton.small(
              heroTag: null,
              tooltip: action.label,
              onPressed: visible ? onTap : null,
              backgroundColor: theme.primaryColor,
              foregroundColor: theme.accentTextColor,
              elevation: 1,
              child: Icon(action.icon),
            ),
          ],
        ),
      ),
    );
  }
}
