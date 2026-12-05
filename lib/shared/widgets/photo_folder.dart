import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/core/ui/material.dart';

/// A small stack of photos fanned like prints in a folder: the cover in
/// front, up to two more peeking out behind it, and a "3 photos" badge.
///
/// With one photo it is just that photo. [photoBuilder] draws photo [index]
/// filling its box. Static (no motion), so it needs no reduced-motion case.
class PhotoFolder extends StatelessWidget {
  const PhotoFolder({
    super.key,
    required this.count,
    required this.photoBuilder,
    this.height = 120,
    this.borderRadius = 18,
    this.semanticLabel,
  });

  final int count;
  final Widget Function(BuildContext context, int index) photoBuilder;
  final double height;
  final double borderRadius;

  /// Read by screen readers in place of the images; defaults to
  /// "N photos".
  final String? semanticLabel;

  /// How far each print behind the cover is offset and tilted.
  static const double _peek = 7;
  static const List<double> _tilt = [0, 0.045, -0.04];

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(0, 3);
    if (shown == 0) return SizedBox(height: height);
    final behind = shown - 1;
    return Semantics(
      label: semanticLabel ?? (shown == 1 ? 'Photo' : '$count photos'),
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Back to front, so the cover paints last.
              for (var i = behind; i >= 1; i--)
                Positioned.fill(
                  top: 0,
                  bottom: _peek * i,
                  left: _peek * i,
                  right: -_peek * i * 0.4,
                  child: Transform.rotate(
                    angle: _tilt[i],
                    child: _print(context, i, dim: true),
                  ),
                ),
              Positioned.fill(
                top: _peek * behind,
                right: _peek * behind,
                child: _print(context, 0),
              ),
              if (shown > 1)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_library_outlined,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$count photos',
                          style: AppTypography.caption(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _print(BuildContext context, int index, {bool dim = false}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            photoBuilder(context, index),
            if (dim) ColoredBox(color: Colors.black.withValues(alpha: 0.15)),
          ],
        ),
      ),
    );
  }
}
