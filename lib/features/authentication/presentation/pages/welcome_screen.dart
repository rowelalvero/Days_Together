import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/shared/widgets/date_stamp.dart';
import 'package:days_together/core/utils/date_helper.dart';
import 'package:intl/intl.dart';

/// The illustrative couple on the welcome card.
final DateTime _sampleStart = DateTime(2023, 2, 14);

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _isNavigating = false;

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(gradient: themeProvider.currentGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.all_inclusive,
                      size: 20,
                      color: theme.accentColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Days Together',
                      style: AppTypography.title(
                        fontSize: 16,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 48),
                Text(
                  'A private timeline for the two of you',
                  style: AppTypography.display(
                    fontSize: 36,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Keep your dates, notes, letters and photos in one '
                  'place only you and your partner can open.',
                  style: AppTypography.body(
                    fontSize: 16,
                    height: 1.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const Spacer(),
                // The moment: a preview of what the couple will see first.
                Center(child: _CounterPreview(theme: theme)),
                const Spacer(),
                _buildActionButton(
                  label: 'Begin Your Story',
                  onPressed: () {
                    if (_isNavigating) return;
                    _isNavigating = true;
                    // The custom fade transition moved to app_router.dart's
                    // Routes.auth route (a CustomTransitionPage), so it
                    // still applies here.
                    context.push(Routes.auth).then((_) {
                      if (mounted) _isNavigating = false;
                    });
                  },
                  theme: theme,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required VoidCallback onPressed,
    required LoveStoryTheme theme,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.accentColor,
          foregroundColor: theme.onAccentColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          label,
          style: AppTypography.button(fontSize: 15, color: theme.onAccentColor),
        ),
      ),
    );
  }
}

/// A small, slightly turned print of the home screen's days counter --
/// what the couple sees once they're paired. Illustrative figures only.
class _CounterPreview extends StatelessWidget {
  const _CounterPreview({required this.theme});

  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: -0.035,
        child: Container(
          width: 248,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            color: theme.secondaryColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.textColor.withValues(alpha: 0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: theme.isDark ? 0.32 : 0.08,
                ),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DateStamp(label: 'Since 14 Feb 2023', theme: theme),
              const SizedBox(height: 12),
              Text(
                // A sample couple, counted live like the real counter so the
                // number always matches the date above it.
                NumberFormat(
                  '#,###',
                ).format(DateHelper.relationshipTotalDays(_sampleStart)),
                style: AppTypography.display(
                  fontSize: 56,
                  fontWeight: FontWeight.w400,
                  height: 1.0,
                  color: theme.accentTextColor,
                ).copyWith(letterSpacing: -1),
              ),
              const SizedBox(height: 4),
              Text(
                'days together',
                style: AppTypography.heading(
                  fontSize: 17,
                  fontWeight: FontWeight.w400,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
