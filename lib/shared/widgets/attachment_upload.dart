import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';

/// Up to [max] attachments as a row of square slots: the current [items] as
/// removable thumbnails, then an "Add" slot while there is room.
///
/// Generic over what an item is (a photo path, a file) -- [thumbnailBuilder]
/// draws one. The first item is labeled as the cover. Every control has a
/// screen-reader label and a 48dp target; while [enabled] is false (e.g.
/// saving) nothing can be added or removed.
class AttachmentUpload extends StatelessWidget {
  const AttachmentUpload({
    super.key,
    required this.items,
    required this.max,
    required this.onAdd,
    required this.onRemove,
    required this.thumbnailBuilder,
    required this.theme,
    this.enabled = true,
    this.noun = 'photo',
    this.coverLabel = 'Cover',
  });

  final List<String> items;
  final int max;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final Widget Function(BuildContext context, String item, int index)
  thumbnailBuilder;
  final LoveStoryTheme theme;
  final bool enabled;

  /// Singular name of an item, for labels ("photo" -> "Add photo").
  final String noun;

  /// Badge on the first item; null for none.
  final String? coverLabel;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    final canAdd = enabled && items.length < max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final side = (constraints.maxWidth - _gap * (max - 1)) / max;
            return Row(
              children: [
                for (var i = 0; i < max; i++) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  SizedBox.square(
                    dimension: side,
                    child: i < items.length
                        ? _thumbnail(context, i)
                        : i == items.length
                        ? _addSlot(canAdd)
                        : _emptySlot(),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          items.isEmpty
              ? 'Add up to $max ${noun}s.'
              : '${items.length} of $max ${noun}s'
                    '${coverLabel != null && items.length > 1 ? ' · the first is the ${coverLabel!.toLowerCase()}' : ''}',
          style: AppTypography.caption(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      ],
    );
  }

  Widget _thumbnail(BuildContext context, int index) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: thumbnailBuilder(context, items[index], index),
        ),
        if (index == 0 && coverLabel != null)
          Positioned(
            left: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                coverLabel!,
                style: AppTypography.caption(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: 'Remove $noun ${index + 1}',
            onPressed: enabled ? () => onRemove(index) : null,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              minimumSize: const Size.square(32),
              fixedSize: const Size.square(32),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ),
      ],
    );
  }

  Widget _addSlot(bool canAdd) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: canAdd,
        label: 'Add $noun, ${items.length} of $max added',
        child: PressableOpacity(
          onTap: canAdd ? onAdd : null,
          behavior: HitTestBehavior.opaque,
          child: Container(
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.accentColor.withValues(alpha: canAdd ? 0.5 : 0.2),
                width: 1.5,
              ),
            ),
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate_outlined,
                    color: canAdd ? theme.accentColor : theme.disabledTextColor,
                    size: 26,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Add $noun',
                    style: AppTypography.caption(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: canAdd
                          ? theme.accentTextColor
                          : theme.disabledTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptySlot() {
    return ExcludeSemantics(
      child: Container(
        decoration: BoxDecoration(
          color: theme.textColor.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.textColor.withValues(alpha: 0.06)),
        ),
      ),
    );
  }
}
