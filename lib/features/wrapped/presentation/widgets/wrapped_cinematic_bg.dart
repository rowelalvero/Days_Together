import 'package:days_together/core/ui/material.dart';

/// Fullscreen Wrapped background. Pages still pass their own list, but
/// every list is the same night (see [WrappedGradients]).
/// Uses [AnimatedContainer] for smooth cross-page color transitions.
class WrappedCinematicBg extends StatelessWidget {
  final List<Color> colors;
  final Widget child;

  const WrappedCinematicBg({
    super.key,
    required this.colors,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: child,
    );
  }
}

/// Per-page background gradient definitions.
class WrappedGradients {
  /// Every page shares one night: a small tone shift inside one neutral,
  /// never hue to hue. The pages differ by their content, not their sky.
  static const _night = [
    Color(0xFF0B0D14),
    Color(0xFF11141C),
    Color(0xFF0B0D14),
  ];

  static const welcome = _night;
  static const days = _night;
  static const growth = _night;
  static const memories = _night;
  static const notes = _night;
  static const bucket = _night;
  static const mood = _night;
  static const calendar = _night;
  static const capsule = _night;
  static const stats = _night;
  static const milestones = _night;
  static const featured = _night;
  static const letter = _night;
  static const finale = _night;

  static List<List<Color>> get all => [
    welcome,
    days,
    growth,
    memories,
    notes,
    bucket,
    mood,
    calendar,
    capsule,
    stats,
    milestones,
    featured,
    letter,
    finale,
  ];
}
