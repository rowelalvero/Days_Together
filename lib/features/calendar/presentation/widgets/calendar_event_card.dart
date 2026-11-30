import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/calendar/domain/entities/calendar_event_model.dart';

/// The day-detail row for a user-created calendar event -- tapping it opens
/// the edit sheet. Extracted from [CalendarScreen]'s `_buildEventCard`
/// (Migration audit item 6), along with the type->color/emoji mappings that
/// method's siblings `_getEventColor`/`_getEventEmoji` provided.
class CalendarEventCard extends StatelessWidget {
  const CalendarEventCard({
    super.key,
    required this.event,
    required this.theme,
    required this.onTap,
  });

  final CalendarEvent event;
  final LoveStoryTheme theme;
  final VoidCallback onTap;

  /// The event type's category color, used only as a small dot.
  static Color colorFor(CalendarEventType type, LoveStoryTheme theme) {
    switch (type) {
      case CalendarEventType.anniversary:
        return theme.accentColor;
      case CalendarEventType.birthday:
        return theme.semantic.warning;
      case CalendarEventType.date:
        return theme.semantic.error;
      case CalendarEventType.travel:
        return theme.semantic.info;
      case CalendarEventType.other:
        return theme.secondaryTextColor;
    }
  }

  static IconData iconFor(CalendarEventType type) {
    switch (type) {
      case CalendarEventType.anniversary:
        return Icons.favorite_outline_rounded;
      case CalendarEventType.birthday:
        return Icons.cake_outlined;
      case CalendarEventType.date:
        return Icons.local_florist_outlined;
      case CalendarEventType.travel:
        return Icons.flight_outlined;
      case CalendarEventType.other:
        return Icons.event_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.08)),
      ),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: theme.textColor.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        iconFor(event.type),
                        size: 18,
                        color: theme.secondaryTextColor,
                      ),
                      Positioned(
                        right: 5,
                        top: 5,
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: colorFor(event.type, theme),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: AppTypography.body(
                          color: theme.textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (event.description?.isNotEmpty ?? false)
                        Text(
                          event.description!,
                          style: AppTypography.caption(
                            color: theme.secondaryTextColor,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (event.time != null)
                  Text(
                    event.time!.format(context),
                    style: AppTypography.captionMono(
                      color: theme.secondaryTextColor,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
