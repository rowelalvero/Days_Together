import 'package:days_together/core/ui/material.dart';

/// The app's card surface.
///
/// Despite the historical name, this is no longer frosted glass: it is one
/// flat raised surface from the active theme's neutral ramp with a quiet
/// hairline, so content (photos, the license, the days counter) carries the
/// color instead of the chrome. Depth on dark themes comes from that surface
/// step, not from blur or shadow.
///
/// `blur` and `opacity` are accepted for source compatibility and ignored:
/// every card in the app shares one fill, so equal things look equal.
/// A caller-supplied [gradient] is still honored, for the few places where
/// a card *is* the content (a rendered object), not chrome.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final double borderRadius;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BoxBorder? border;
  final Gradient? gradient;

  const GlassContainer({
    super.key,
    required this.child,
    this.blur = 0.0,
    this.opacity = 0.1,
    this.borderRadius = 16.0,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.border,
    this.gradient,
  });

  /// The shared card fill for [brightness]: a lighter step over the page on
  /// dark themes, near-white paper on light ones.
  static Color fillFor(Brightness brightness) => brightness == Brightness.light
      ? Colors.white.withValues(alpha: 0.72)
      : Colors.white.withValues(alpha: 0.05);

  /// The shared hairline: the ink at ~8%.
  static Color hairlineFor(Brightness brightness) =>
      brightness == Brightness.light
      ? Colors.black.withValues(alpha: 0.08)
      : Colors.white.withValues(alpha: 0.08);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? fillFor(brightness) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: border ?? Border.all(color: hairlineFor(brightness)),
      ),
      // A transparent Material inside the fill, so ListTiles and InkWells in
      // a card paint their ripple on the card rather than under it.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
