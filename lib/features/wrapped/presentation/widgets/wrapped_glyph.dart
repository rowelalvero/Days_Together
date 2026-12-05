import 'package:days_together/core/ui/material.dart';

/// Wrapped's ink: every page sits on the same night, so the year reads as
/// one story. White type, one rose accent for the figure that matters.
abstract final class WrappedInk {
  static const Color night = Color(0xFF0B0D14);
  static const Color nightRaised = Color(0xFF11141C);
  static const Color accent = Color(0xFFFF8FA3);
}

/// Renders a Wrapped emoji as a line icon from one set. The emoji stay in
/// the data and copy models; only the rendering changes.
class WrappedGlyph extends StatelessWidget {
  const WrappedGlyph(this.emoji, {super.key, this.size = 24, this.color});

  final String emoji;
  final double size;
  final Color? color;

  static const Map<String, IconData> _icons = {
    '\u2764\ufe0f': Icons.favorite_rounded,
    '\u2764': Icons.favorite_rounded,
    '\u{1F49C}': Icons.favorite_rounded,
    '\u{1F499}': Icons.favorite_rounded,
    '\u{1F49B}': Icons.favorite_rounded,
    '\u{1F49A}': Icons.favorite_rounded,
    '\u{1F495}': Icons.favorite_rounded,
    '\u{1F48C}': Icons.mail_outline_rounded,
    '\u{1F4F8}': Icons.photo_camera_outlined,
    '\u{1F4F7}': Icons.photo_camera_outlined,
    '\u{1F5BC}\ufe0f': Icons.image_outlined,
    '\u{1FAA3}': Icons.checklist_rounded,
    '\u2705': Icons.check_circle_outline_rounded,
    '\u{1F4C5}': Icons.calendar_today_outlined,
    '\u{1F5D3}\ufe0f': Icons.calendar_month_outlined,
    '\u{1F381}': Icons.mark_email_unread_outlined,
    '\u{1F4E6}': Icons.inventory_2_outlined,
    '\u23F3': Icons.hourglass_empty_rounded,
    '\u2728': Icons.star_outline_rounded,
    '\u{1F31F}': Icons.star_outline_rounded,
    '\u{1F319}': Icons.nightlight_outlined,
    '\u2600\ufe0f': Icons.wb_sunny_outlined,
    '\u{1F389}': Icons.celebration_outlined,
    '\u{1F38A}': Icons.celebration_outlined,
    '\u2708\ufe0f': Icons.flight_outlined,
    '\u{1F60A}': Icons.sentiment_satisfied_outlined,
  };

  @override
  Widget build(BuildContext context) => Icon(
    _icons[emoji] ?? Icons.circle_outlined,
    size: size,
    color: color ?? Colors.white.withValues(alpha: 0.72),
  );
}
