import 'dart:math' as math;

import 'package:days_together/shared/models/app_settings.dart';
import 'package:days_together/core/ui/material.dart';

class ThemeManager {
  // Each preset is one flat, faintly tinted neutral ramp plus a single
  // accent that carries the theme's personality. Field roles:
  //   backgroundColor -- the page
  //   secondaryColor  -- a solid card surface (one step up from the page)
  //   primaryColor    -- sheets, dialogs and pickers (one more step up)
  //   cardColor       -- translucent card fill composited over the page
  //   textColor       -- primary ink; secondary/muted ink derive from it
  //   accentColor     -- selection, the primary action, the one key figure
  // Surfaces never carry hue on their own; the color lives in the accent
  // and in the couple's own content (photos, the license, the counter).
  static Map<ThemeType, LoveStoryTheme> themes = {
    ThemeType.midnightRose: const LoveStoryTheme(
      name: 'Midnight Ink',
      primaryColor: Color(0xFF1A1E28),
      secondaryColor: Color(0xFF11141C),
      backgroundColor: Color(0xFF0B0D14),
      textColor: Color(0xFFEEF0F5),
      cardColor: Color(0x0DFFFFFF),
      accentColor: Color(0xFFFF5C7A),
      isDark: true,
    ),
    ThemeType.liquidGlass: const LoveStoryTheme(
      name: 'Harbor Blue',
      primaryColor: Color(0xFF18212B),
      secondaryColor: Color(0xFF10171F),
      backgroundColor: Color(0xFF0A0F15),
      textColor: Color(0xFFEAF1F6),
      cardColor: Color(0x0DFFFFFF),
      accentColor: Color(0xFF7CC4E4),
      isDark: true,
    ),
    ThemeType.pink: const LoveStoryTheme(
      name: 'Rose Quartz',
      primaryColor: Color(0xFF271F22),
      secondaryColor: Color(0xFF1D1719),
      backgroundColor: Color(0xFF161113),
      textColor: Color(0xFFF3ECEE),
      cardColor: Color(0x0DFFFFFF),
      accentColor: Color(0xFFF2A0B4),
      isDark: true,
    ),
    ThemeType.deepPurple: const LoveStoryTheme(
      name: 'Violet Dusk',
      primaryColor: Color(0xFF201E2A),
      secondaryColor: Color(0xFF16151E),
      backgroundColor: Color(0xFF100F16),
      textColor: Color(0xFFEFEDF5),
      cardColor: Color(0x0DFFFFFF),
      accentColor: Color(0xFFC4A8F0),
      isDark: true,
    ),
    ThemeType.offWhite: const LoveStoryTheme(
      name: 'Keepsake Paper',
      primaryColor: Color(0xFFFDFBF7),
      secondaryColor: Color(0xFFFDFBF7),
      backgroundColor: Color(0xFFF7F4EE),
      textColor: Color(0xFF1F1B16),
      cardColor: Color(0xB3FFFFFF),
      accentColor: Color(0xFFC8436F),
      isDark: false,
    ),
  };

  static LoveStoryTheme getTheme(ThemeType type) {
    return themes[type] ?? themes[ThemeType.midnightRose]!;
  }

  /// Build a custom theme from AppSettings color values.
  ///
  /// The Dark/Light toggle picks the text ink, but a user can pair "Dark"
  /// with pastel colors (or "Light" with deep ones) and end up with ~1:1
  /// text. When the requested ink falls below 3:1 against any gradient stop
  /// and the opposite ink reads better, the opposite ink wins -- and
  /// `isDark`/`cardColor` follow it so surfaces stay coherent with the text.
  static LoveStoryTheme buildCustomTheme(AppSettings settings) {
    final surfaces = [
      Color(settings.customPrimaryColor),
      Color(settings.customSecondaryColor),
      Color(settings.customBackgroundColor),
    ];
    final requested = settings.customIsDark
        ? ThemeContrast.lightInk
        : ThemeContrast.darkInk;
    final opposite = settings.customIsDark
        ? ThemeContrast.darkInk
        : ThemeContrast.lightInk;
    final requestedRatio = ThemeContrast.minRatio(requested, surfaces);
    final flip =
        requestedRatio < ThemeContrast.minLargeText &&
        ThemeContrast.minRatio(opposite, surfaces) > requestedRatio;
    final isDark = flip ? !settings.customIsDark : settings.customIsDark;

    return LoveStoryTheme(
      name: 'Custom',
      primaryColor: surfaces[0],
      secondaryColor: surfaces[1],
      backgroundColor: surfaces[2],
      textColor: isDark ? ThemeContrast.lightInk : ThemeContrast.darkInk,
      cardColor: isDark ? const Color(0x0DFFFFFF) : const Color(0xB3FFFFFF),
      accentColor: Color(settings.customAccentColor),
      isDark: isDark,
    );
  }

  /// Resolve the active theme, accounting for custom type.
  static LoveStoryTheme resolveTheme(ThemeType type, AppSettings settings) {
    if (type == ThemeType.custom) {
      return buildCustomTheme(settings);
    }
    return getTheme(type);
  }

  /// The page background. Presets are flat: the "gradient" is a single
  /// color, so every screen that paints `currentGradient` gets one calm
  /// surface. Only the Custom theme keeps a real three-stop gradient,
  /// because there the user chose those colors themselves.
  static LinearGradient getGradient(ThemeType type, {AppSettings? settings}) {
    if (type == ThemeType.custom && settings != null) {
      final theme = buildCustomTheme(settings);
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          theme.primaryColor,
          theme.secondaryColor,
          theme.backgroundColor,
        ],
        stops: const [0.0, 0.5, 1.0],
      );
    }
    final bg = getTheme(type).backgroundColor;
    return LinearGradient(colors: [bg, bg]);
  }
}

/// WCAG 2.x contrast math for theme colors. Used to keep user-chosen custom
/// colors readable and to pick the ink drawn on top of an accent fill.
abstract final class ThemeContrast {
  static const Color lightInk = Colors.white;
  static const Color darkInk = Color(0xFF1F1B16);

  /// WCAG minimum for body text.
  static const double minBodyText = 4.5;

  /// WCAG minimum for large text and UI components.
  static const double minLargeText = 3.0;

  /// Contrast ratio between two opaque colors, from 1 (none) to 21.
  static double ratio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// The worst contrast [ink] has against any of [surfaces].
  static double minRatio(Color ink, Iterable<Color> surfaces) =>
      surfaces.map((s) => ratio(ink, s)).reduce(math.min);

  /// Whichever of [lightInk]/[darkInk] reads better on [surface].
  static Color onColor(Color surface) =>
      ratio(lightInk, surface) >= ratio(darkInk, surface) ? lightInk : darkInk;

  /// [ink] at the lowest opacity, from [preferredAlpha] upward in 5% steps,
  /// that still meets [minimum] once composited onto every one of
  /// [surfaces] -- so secondary text dims for hierarchy only as far as it
  /// stays readable. Fully opaque if no lower opacity qualifies.
  static Color dimmed(
    Color ink,
    List<Color> surfaces, {
    double preferredAlpha = 0.6,
    double minimum = minBodyText,
  }) {
    for (var step = 0; preferredAlpha + step * 0.05 < 1; step++) {
      final candidate = ink.withValues(alpha: preferredAlpha + step * 0.05);
      final readable = surfaces.every(
        (s) => ratio(Color.alphaBlend(candidate, s), s) >= minimum,
      );
      if (readable) return candidate;
    }
    return ink.withValues(alpha: 1);
  }

  /// [color] unchanged if it already meets [minimum] on every one of
  /// [surfaces]; otherwise mixed toward [toward] in 5% steps until it does,
  /// keeping as much of its hue as readability allows.
  static Color readable(
    Color color,
    List<Color> surfaces, {
    required Color toward,
    double minimum = minBodyText,
  }) {
    for (var step = 0; step <= 20; step++) {
      final candidate = Color.lerp(color, toward, step / 20)!;
      if (minRatio(candidate, surfaces) >= minimum) return candidate;
    }
    return toward;
  }
}

/// Spacing scale (Phase 7 of the architecture migration, design-system.md).
@immutable
class LoveStorySpacing {
  final double xs, sm, md, lg, xl, xxl;

  const LoveStorySpacing({
    this.xs = 4,
    this.sm = 8,
    this.md = 16,
    this.lg = 24,
    this.xl = 32,
    this.xxl = 48,
  });
}

/// Corner-radius scale (Phase 7, design-system.md). `pill` is deliberately
/// large enough to fully round any realistic control height, not a fixed
/// "half of some specific height" value.
@immutable
class LoveStoryRadii {
  final double sm, md, lg, pill;

  const LoveStoryRadii({
    this.sm = 8,
    this.md = 12,
    this.lg = 16,
    this.pill = 999,
  });
}

/// Elevation scale (Phase 7, design-system.md) -- shadow "depth" steps, not
/// tied to Material's own `elevation` property specifically.
@immutable
class LoveStoryElevation {
  final double flat, low, medium, high;

  const LoveStoryElevation({
    this.flat = 0,
    this.low = 2,
    this.medium = 4,
    this.high = 8,
  });
}

/// Animation duration/curve scale (Phase 7, design-system.md).
@immutable
class LoveStoryMotion {
  final Duration fast, normal, slow;
  final Curve standard, emphasized;

  /// The one easing curve the app uses: a soft ease-out with no overshoot.
  static const Curve easeOut = Cubic(0.22, 1, 0.36, 1);

  const LoveStoryMotion({
    this.fast = const Duration(milliseconds: 150),
    this.normal = const Duration(milliseconds: 300),
    this.slow = const Duration(milliseconds: 500),
    this.standard = LoveStoryMotion.easeOut,
    this.emphasized = LoveStoryMotion.easeOut,
  });
}

/// State colors (Phase 7, design-system.md) -- deliberately separate from
/// [LoveStoryTheme]'s 6 aesthetic colors (`primaryColor` etc.), which express
/// the app's romantic visual identity per selected theme and must not be
/// conflated with colors that mean something regardless of which theme is
/// active (a destructive-action confirmation, a sync error, a success
/// toast). A theme whose accent color happens to be red-adjacent must not
/// accidentally make error states unreadable or success states look like
/// warnings.
@immutable
class LoveStorySemantic {
  final Color success, warning, error, info;

  /// The error tone as a constant, for the few call sites with no theme in
  /// scope (it matches every theme's [error]).
  static const Color errorDefault = Color(0xFFE5484D);

  /// A red fill behind white text (destructive buttons, error snackbars).
  /// [errorDefault] darkened ~10%: white on it is 4.7:1, where white on
  /// [errorDefault] is 3.9:1, on `Colors.red` 3.7:1 and on
  /// `Colors.redAccent` 3.2:1. Theme-independent, since the ink is white.
  static const Color errorFill = Color(0xFFCF4146);

  const LoveStorySemantic({
    this.success = const Color(0xFF4CC38A),
    this.warning = const Color(0xFFE0A040),
    this.error = errorDefault,
    this.info = const Color(0xFF6E9BE8),
  });
}

/// The app's design-token bundle (Phase 7 of the architecture migration).
/// A `ThemeExtension<LoveStoryTheme>` -- Flutter's own mechanism for
/// app-specific theme tokens -- so `Theme.of(context).extension<LoveStoryTheme>()`
/// works as a typed accessor alongside the existing `ThemeController`-based
/// `ref.watch(themeControllerProvider).currentLoveTheme` access pattern; the
/// two compose (see design-system.md's "Material 3 / Google Fonts
/// configuration" section) rather than one replacing the other in this phase.
///
/// The original 8 fields (`name` through `isDark`) are unchanged -- this is
/// a pure token *addition*, not a redesign; no color, gradient, or typeface
/// choice changes what the app looks like today.
@immutable
class LoveStoryTheme extends ThemeExtension<LoveStoryTheme> {
  final String name;
  final Color primaryColor;
  final Color secondaryColor;
  final Color backgroundColor;
  final Color textColor;
  final Color cardColor;
  final Color accentColor;
  final bool isDark;
  final LoveStorySpacing spacing;
  final LoveStoryRadii radii;
  final LoveStoryElevation elevation;
  final LoveStoryMotion motion;
  final LoveStorySemantic semantic;

  const LoveStoryTheme({
    required this.name,
    required this.primaryColor,
    required this.secondaryColor,
    required this.backgroundColor,
    required this.textColor,
    required this.cardColor,
    required this.accentColor,
    this.isDark = true,
    this.spacing = const LoveStorySpacing(),
    this.radii = const LoveStoryRadii(),
    this.elevation = const LoveStoryElevation(),
    this.motion = const LoveStoryMotion(),
    this.semantic = const LoveStorySemantic(),
  });

  /// Text/icon color for content drawn on an [accentColor] fill. Several
  /// accents are pastel (Azure, Rose Quartz, Neon Violet), where white
  /// sits below 2:1.
  Color get onAccentColor => ThemeContrast.onColor(accentColor);

  /// The two surfaces text most often sits on: the page background and a
  /// [cardColor] card over it (cards are translucent, so composited).
  List<Color> get _textSurfaces => [
    backgroundColor,
    Color.alphaBlend(cardColor, backgroundColor),
  ];

  /// Muted text (captions, metadata, helper copy). Replaces ad-hoc
  /// `textColor.withValues(alpha: 0.4-0.6)`, which measured as low as
  /// 2.2:1 on the old light theme and 3:1 on every dark theme at 0.4: this is
  /// [textColor] dimmed only as far as 4.5:1 allows on both surfaces.
  Color get secondaryTextColor =>
      ThemeContrast.dimmed(textColor, _textSurfaces);

  /// [accentColor] for text (links, highlighted labels, accented headings).
  /// Unchanged where the accent already reads at 4.5:1; deepened toward
  /// [textColor] where it doesn't (Keepsake Paper's rose on paper).
  /// Fills, icons and borders keep using [accentColor] itself.
  Color get accentTextColor => ThemeContrast.readable(accentColor, [
    ..._textSurfaces,
    // Accent text often sits on an accent-tinted chip or callout (fills
    // run 0.08-0.15); Keepsake Paper's rose was 3.5-4.1:1 there.
    for (final surface in _textSurfaces)
      Color.alphaBlend(accentColor.withValues(alpha: maxAccentTint), surface),
  ], toward: textColor);

  /// The strongest accent tint a fill behind [accentTextColor] text may
  /// use and still keep that text at 4.5:1.
  static const double maxAccentTint = 0.15;

  /// [LoveStorySemantic.error] for text (error messages, destructive
  /// actions). The raw red is 3.6:1 on Keepsake Paper and ~4.2:1 on the
  /// dark themes; fills, borders and icons keep using the raw tone.
  Color get errorTextColor => readableText(semantic.error);

  /// Any status color ([semantic] success/warning/info, a category color)
  /// for text: unchanged where it already reads at 4.5:1, deepened toward
  /// [textColor] where it doesn't.
  Color readableText(Color color) =>
      ThemeContrast.readable(color, _textSurfaces, toward: textColor);

  /// Text in a disabled or switched-off state. Deliberately faint and
  /// exempt from the 4.5:1 rule (WCAG 1.4.3 excludes inactive components);
  /// anything a user should read uses [secondaryTextColor] instead.
  Color get disabledTextColor => textColor.withValues(alpha: 0.38);

  @override
  LoveStoryTheme copyWith({
    String? name,
    Color? primaryColor,
    Color? secondaryColor,
    Color? backgroundColor,
    Color? textColor,
    Color? cardColor,
    Color? accentColor,
    bool? isDark,
    LoveStorySpacing? spacing,
    LoveStoryRadii? radii,
    LoveStoryElevation? elevation,
    LoveStoryMotion? motion,
    LoveStorySemantic? semantic,
  }) {
    return LoveStoryTheme(
      name: name ?? this.name,
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      textColor: textColor ?? this.textColor,
      cardColor: cardColor ?? this.cardColor,
      accentColor: accentColor ?? this.accentColor,
      isDark: isDark ?? this.isDark,
      spacing: spacing ?? this.spacing,
      radii: radii ?? this.radii,
      elevation: elevation ?? this.elevation,
      motion: motion ?? this.motion,
      semantic: semantic ?? this.semantic,
    );
  }

  @override
  LoveStoryTheme lerp(ThemeExtension<LoveStoryTheme>? other, double t) {
    if (other is! LoveStoryTheme) return this;
    // The 6 aesthetic colors and the 4 semantic colors interpolate smoothly
    // (this is what ThemeExtension.lerp exists for -- smooth theme-switch
    // transitions). The non-color token groups (spacing/radii/elevation/
    // motion) and the discrete fields (name/isDark) don't have a meaningful
    // interpolated value, so they switch at the midpoint instead, matching
    // how Flutter's own ThemeData.lerp treats non-interpolable fields.
    return LoveStoryTheme(
      name: t < 0.5 ? name : other.name,
      primaryColor: Color.lerp(primaryColor, other.primaryColor, t)!,
      secondaryColor: Color.lerp(secondaryColor, other.secondaryColor, t)!,
      backgroundColor: Color.lerp(backgroundColor, other.backgroundColor, t)!,
      textColor: Color.lerp(textColor, other.textColor, t)!,
      cardColor: Color.lerp(cardColor, other.cardColor, t)!,
      accentColor: Color.lerp(accentColor, other.accentColor, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
      spacing: t < 0.5 ? spacing : other.spacing,
      radii: t < 0.5 ? radii : other.radii,
      elevation: t < 0.5 ? elevation : other.elevation,
      motion: t < 0.5 ? motion : other.motion,
      semantic: LoveStorySemantic(
        success: Color.lerp(semantic.success, other.semantic.success, t)!,
        warning: Color.lerp(semantic.warning, other.semantic.warning, t)!,
        error: Color.lerp(semantic.error, other.semantic.error, t)!,
        info: Color.lerp(semantic.info, other.semantic.info, t)!,
      ),
    );
  }
}
