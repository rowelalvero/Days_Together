import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The back button and title row at the top of [WrappedArchiveScreen].
///
/// Replaces the `SliverAppBar`/`FlexibleSpaceBar` the screen used to
/// declare against a hardcoded dark palette. The archive is reached from
/// Settings, not from inside the cinematic Wrapped playback, so it wears
/// the app theme like every other pushed screen -- the dark treatment
/// starts when a year is actually opened.
class WrappedArchiveAppBar extends StatelessWidget {
  const WrappedArchiveAppBar({super.key, required this.theme});

  final LoveStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: theme.textColor,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Wrapped Archive',
                  style: AppTypography.cormorant(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
                Text(
                  'Replay any year you have shared.',
                  style: AppTypography.spectral(
                    fontSize: 12,
                    color: theme.textColor.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
