import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// The app's bottom sheet: an opaque sheet surface in the active theme
/// (never see-through, see GlassContainer.sheet), a drag handle, an optional
/// [title], safe-area and keyboard padding. [builder] supplies the content.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext).extension<LoveStoryTheme>();
      final ink =
          theme?.textColor ?? Theme.of(sheetContext).colorScheme.onSurface;
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: GlassContainer(
          sheet: true,
          borderRadius: 24,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    child: Text(
                      title,
                      style: AppTypography.heading(fontSize: 20, color: ink),
                    ),
                  ),
                builder(sheetContext),
              ],
            ),
          ),
        ),
      );
    },
  );
}
