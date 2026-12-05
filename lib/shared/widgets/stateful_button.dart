import 'dart:async';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/widgets/reduced_motion.dart';

enum _Phase { idle, busy, done, failed }

/// A primary button for an async action that shows its own progress: a
/// spinner while [onPressed] runs, a check when it completes, and an error
/// with a retry when it throws. It can't be pressed twice while busy.
///
/// The outcome is announced to screen readers (live region). Phase changes
/// cross-fade, instantly under "reduce motion".
class StatefulButton extends StatefulWidget {
  const StatefulButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.theme,
    this.icon,
    this.busyLabel = 'Saving…',
    this.doneLabel = 'Saved',
    this.failedLabel = 'Couldn’t save. Try again',
    this.height = 52,
  });

  final String label;

  /// Null disables the button. Throwing marks the attempt as failed;
  /// returning `false` means it didn't happen (e.g. a validation message was
  /// shown instead), so the button simply returns to idle.
  final Future<Object?> Function()? onPressed;
  final LoveStoryTheme theme;
  final IconData? icon;
  final String busyLabel;
  final String doneLabel;
  final String failedLabel;
  final double height;

  @override
  State<StatefulButton> createState() => _StatefulButtonState();
}

class _StatefulButtonState extends State<StatefulButton> {
  _Phase _phase = _Phase.idle;

  /// Returns the button to idle after "Saved"; cancelled if the button goes
  /// away first (e.g. a sheet that closes on save).
  Timer? _settle;

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  Future<void> _press() async {
    final action = widget.onPressed;
    if (action == null || _phase == _Phase.busy) return;
    setState(() => _phase = _Phase.busy);
    try {
      final outcome = await action();
      if (!mounted) return;
      if (outcome == false) {
        setState(() => _phase = _Phase.idle);
        return;
      }
      setState(() => _phase = _Phase.done);
      _settle?.cancel();
      _settle = Timer(const Duration(milliseconds: 1400), () {
        if (mounted && _phase == _Phase.done) {
          setState(() => _phase = _Phase.idle);
        }
      });
    } catch (e) {
      debugPrint('StatefulButton: action failed: $e');
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final failed = _phase == _Phase.failed;
    final fill = failed ? LoveStorySemantic.errorFill : theme.accentColor;
    final ink = failed ? Colors.white : theme.onAccentColor;
    final (Widget lead, String text) = switch (_phase) {
      _Phase.idle => (
        widget.icon == null
            ? const SizedBox.shrink()
            : Icon(widget.icon, size: 20, color: ink),
        widget.label,
      ),
      _Phase.busy => (
        SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: ink),
        ),
        widget.busyLabel,
      ),
      _Phase.done => (
        Icon(Icons.check_rounded, size: 20, color: ink),
        widget.doneLabel,
      ),
      _Phase.failed => (
        Icon(Icons.refresh_rounded, size: 20, color: ink),
        widget.failedLabel,
      ),
    };
    final hasLead = _phase != _Phase.idle || widget.icon != null;

    return Semantics(
      liveRegion: _phase != _Phase.idle,
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: ElevatedButton(
          onPressed: widget.onPressed == null || _phase == _Phase.busy
              ? null
              : _press,
          style: ElevatedButton.styleFrom(
            backgroundColor: fill,
            foregroundColor: ink,
            disabledBackgroundColor: fill.withValues(
              alpha: _phase == _Phase.busy ? 1 : 0.4,
            ),
            disabledForegroundColor: ink,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: AnimatedSwitcher(
            duration: prefersReducedMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: Row(
              key: ValueKey(_phase),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasLead) ...[lead, const SizedBox(width: 10)],
                Flexible(
                  child: Text(
                    text,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.button(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
