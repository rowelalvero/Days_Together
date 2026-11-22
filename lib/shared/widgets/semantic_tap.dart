import 'package:flutter/material.dart';

/// A custom-drawn tap target that assistive technology treats as a real
/// control: one node with [label], a button role (or checkbox, when
/// [checked] is set), optional selected state, disabled when [onTap] is
/// null, and the tap action wired to [onTap].
///
/// Use it where the design calls for a bespoke shape (a circle, a pill, an
/// avatar) instead of an IconButton. The child's own semantics are replaced
/// by [label], so put any visible text into the label too.
///
/// [minTapTarget] grows the hit area around the child without changing how
/// it looks: 48 for the Android/Material guideline, 24 for WCAG 2.2's
/// minimum where the surrounding layout can't spare more.
///
/// Pressing dims the child (opacity only, so nothing shifts) -- a bare
/// GestureDetector gave custom controls no tap feedback at all. The dim is
/// instant when the platform asks for reduced motion.
class SemanticTap extends StatefulWidget {
  const SemanticTap({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.selected,
    this.checked,
    this.minTapTarget = 0,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool? selected;
  final bool? checked;
  final double minTapTarget;

  /// Opacity of the child while pressed.
  static const double pressedOpacity = 0.6;

  @override
  State<SemanticTap> createState() => _SemanticTapState();
}

class _SemanticTapState extends State<SemanticTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    Widget target = AnimatedOpacity(
      opacity: _pressed && enabled ? SemanticTap.pressedOpacity : 1,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: widget.child,
    );
    if (widget.minTapTarget > 0) {
      target = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minTapTarget,
          minHeight: widget.minTapTarget,
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: target),
      );
    }
    return Semantics(
      container: true,
      button: widget.checked == null,
      checked: widget.checked,
      selected: widget.selected,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        child: target,
      ),
    );
  }
}
