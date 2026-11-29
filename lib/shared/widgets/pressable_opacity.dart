import 'package:flutter/widgets.dart';

/// A tap-only [GestureDetector] that dims its child while pressed.
///
/// Custom-drawn controls built on a bare GestureDetector gave no visual
/// response to a tap (ui-ux-pro-max: "tap feedback within 80-150ms"). This
/// keeps GestureDetector's API for the tap case -- so call sites swap the
/// class name and nothing else -- and adds an opacity-only pressed state:
/// nothing moves or resizes, it is instant under reduced motion, and a
/// disabled control ([onTap] null) never dims.
///
/// Semantics are untouched: label the control with a surrounding Semantics
/// (or use [SemanticTap], which builds on this).
class PressableOpacity extends StatefulWidget {
  const PressableOpacity({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior,
    this.excludeFromSemantics = false,
  });

  final GestureTapCallback? onTap;
  final Widget child;
  final HitTestBehavior? behavior;
  final bool excludeFromSemantics;

  /// Opacity of the child while pressed.
  static const double pressedOpacity = 0.6;

  @override
  State<PressableOpacity> createState() => _PressableOpacityState();
}

class _PressableOpacityState extends State<PressableOpacity> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      behavior: widget.behavior,
      excludeFromSemantics: widget.excludeFromSemantics,
      child: AnimatedOpacity(
        opacity: _pressed && enabled ? PressableOpacity.pressedOpacity : 1,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
