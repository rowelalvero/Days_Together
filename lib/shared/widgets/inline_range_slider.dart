import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';

/// A stepped slider with its scale written inline beneath the track (1 … 10),
/// the current step emphasized, and every step label tappable.
///
/// Built on Material's [Slider], so it keeps keyboard and screen-reader
/// support; [semanticFormatter] makes the spoken value meaningful
/// ("7, Happy").
class InlineRangeSlider extends StatelessWidget {
  const InlineRangeSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.theme,
    this.min = 1,
    this.max = 10,
    this.semanticFormatter,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final LoveStoryTheme theme;
  final int min;
  final int max;
  final String Function(int value)? semanticFormatter;

  @override
  Widget build(BuildContext context) {
    final steps = max - min;
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 6,
            activeTrackColor: theme.accentColor,
            inactiveTrackColor: theme.textColor.withValues(alpha: 0.1),
            thumbColor: theme.accentColor,
            overlayColor: theme.accentColor.withValues(alpha: 0.12),
            activeTickMarkColor: theme.onAccentColor.withValues(alpha: 0.6),
            inactiveTickMarkColor: theme.textColor.withValues(alpha: 0.25),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
          ),
          child: Slider(
            value: value.clamp(min, max).toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: steps,
            semanticFormatterCallback: semanticFormatter == null
                ? null
                : (v) => semanticFormatter!(v.round()),
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        // The scale, aligned under the slider's step positions (the track is
        // inset by the thumb overlay radius on each side).
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return SizedBox(
                  height: 32,
                  child: Stack(
                    // The end labels are centered on the first and last
                    // ticks, so they overhang the row; don't clip them.
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = 0; i <= steps; i++)
                        Positioned(
                          left: width * i / steps - 16,
                          width: 32,
                          top: 0,
                          bottom: 0,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            // Pointer shortcut; the Slider above is the
                            // accessible control.
                            excludeFromSemantics: true,
                            onTap: () => onChanged(min + i),
                            child: Center(
                              child: Text(
                                '${min + i}',
                                style: AppTypography.caption(
                                  fontSize: min + i == value ? 13 : 12,
                                  fontWeight: min + i == value
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: min + i == value
                                      ? theme.accentTextColor
                                      : theme.secondaryTextColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
