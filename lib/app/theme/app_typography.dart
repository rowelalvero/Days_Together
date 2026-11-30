import 'package:days_together/core/ui/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The app's type system.
///
/// - **Instrument Sans** is the interface face: body, labels, buttons,
///   captions and card titles.
/// - **Spectral** is the keepsake face, kept for large headlines and for the
///   couple's own written words (letters, notes, chat). Headlines set at
///   400-500, never bold.
/// - **JetBrains Mono** sets figures and meta: dates, codes, counts.
///
/// Weights are normalized here rather than at ~400 call sites: interface
/// text tops out at 600 for rare emphasis, serif headlines at 500, so
/// hierarchy comes from size and color instead of weight. Headline roles
/// also drop italic (emphasis by italic reads as decoration), and no role
/// goes below the 11px caption minimum.
class AppTypography {
  static const double _minSize = 11;

  /// Interface text: anything heavier than 600 is clamped to 600.
  static FontWeight _sansWeight(FontWeight? weight, FontWeight fallback) {
    final w = weight ?? fallback;
    return w.value > 600 ? FontWeight.w600 : w;
  }

  /// Serif headlines: anything heavier than 500 is clamped to 500.
  static FontWeight _serifWeight(FontWeight? weight, FontWeight fallback) {
    final w = weight ?? fallback;
    return w.value > 500 ? FontWeight.w500 : w;
  }

  static double? _size(double? size, [double? fallback]) {
    final s = size ?? fallback;
    if (s == null) return null;
    return s < _minSize ? _minSize : s;
  }

  /// Negative tracking only belongs on large display text.
  static double? _tracking(double? spacing, double? size) {
    if (spacing == null) return null;
    if (spacing < 0 && (size ?? 14) < 24) return 0;
    return spacing;
  }

  static TextStyle _sans({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    required FontWeight fallbackWeight,
    double? height,
    double? letterSpacing,
  }) {
    return GoogleFonts.instrumentSans(
      fontSize: fontSize,
      fontWeight: _sansWeight(fontWeight, fallbackWeight),
      color: color,
      height: height,
      letterSpacing: _tracking(letterSpacing, fontSize),
    );
  }

  static TextStyle _serif({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    required FontWeight fallbackWeight,
    double? height,
    FontStyle? fontStyle,
  }) {
    return GoogleFonts.spectral(
      fontSize: fontSize,
      fontWeight: _serifWeight(fontWeight, fallbackWeight),
      color: color,
      height: height,
      fontStyle: fontStyle,
    );
  }

  static TextStyle _mono({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: _sansWeight(fontWeight, FontWeight.w400),
      color: color,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Page titles and the large figures (days together). Serif, 500.
  static TextStyle display({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _serif(
      fontSize: _size(fontSize, 28.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height ?? 1.15,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  }

  /// Section headings. Serif, 500.
  static TextStyle heading({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _serif(
      fontSize: _size(fontSize, 20.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height,
    );
  }

  /// Card and row titles. Interface face, 500.
  static TextStyle title({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _sans(
      fontSize: _size(fontSize, 16.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height,
    );
  }

  /// Small category label above a card's content. Sentence case, no
  /// tracking.
  static TextStyle cardCategory({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    double? letterSpacing,
  }) {
    return _sans(
      fontSize: _size(fontSize, 12.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height,
      letterSpacing: letterSpacing == null ? 0 : letterSpacing.clamp(0, 0.2),
    );
  }

  static TextStyle body({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _sans(
      fontSize: _size(fontSize, 14.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w400,
      color: color,
      height: height,
    );
  }

  static TextStyle bodyLarge({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _sans(
      fontSize: _size(fontSize, 15.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height,
    );
  }

  static TextStyle bodyMedium({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _sans(
      fontSize: _size(fontSize, 13.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w400,
      color: color,
      height: height,
    );
  }

  /// Codes, PINs and hex input. Tabular mono.
  static TextStyle bodyMono({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _mono(
      fontSize: _size(fontSize, 13.0),
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  static TextStyle button({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _sans(
      fontSize: _size(fontSize, 14.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height,
    );
  }

  static TextStyle caption({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _sans(
      fontSize: _size(fontSize, 12.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w400,
      color: color,
      height: height,
    );
  }

  /// Dates, counts and other meta. Tabular mono.
  static TextStyle captionMono({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
  }) {
    return _mono(
      fontSize: _size(fontSize, 12.0),
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  /// The couple's own written words: chat bubbles, notes, letters. Serif,
  /// and italic is allowed here because it is content, not chrome.
  static TextStyle lora({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    FontStyle? fontStyle,
  }) {
    return _serif(
      fontSize: _size(fontSize, 14.0),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w400,
      color: color,
      height: height,
      fontStyle: fontStyle,
    );
  }

  /// Headline serif (page and onboarding titles). Upright only.
  static TextStyle cormorant({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    FontStyle? fontStyle,
  }) {
    return _serif(
      fontSize: _size(fontSize),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w500,
      color: color,
      height: height,
      fontStyle: FontStyle.normal,
    );
  }

  /// Headline serif (page and onboarding titles). Upright only.
  static TextStyle spectral({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    FontStyle? fontStyle,
  }) {
    return _serif(
      fontSize: _size(fontSize),
      fontWeight: fontWeight,
      fallbackWeight: FontWeight.w400,
      color: color,
      height: height,
      fontStyle: FontStyle.normal,
    );
  }
}
