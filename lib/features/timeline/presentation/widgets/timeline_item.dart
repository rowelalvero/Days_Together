import 'package:days_together/shared/models/timeline_model.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/features/timeline/presentation/pages/memory_detail_screen.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/core/storage/storage_url_service.dart';
import 'package:days_together/shared/widgets/storage_image.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/timeline/presentation/widgets/memory_photo.dart';
import 'package:days_together/shared/widgets/photo_folder.dart';
import 'package:animations/animations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:days_together/app/theme/app_typography.dart';

import 'package:intl/intl.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';

/// Shown while a memory's image is resolving, or when it has none.
const AssetImage _kTimelineFallbackImage = AssetImage(
  'assets/images/app_icon.png',
);

class TimelineItemWidget extends ConsumerStatefulWidget {
  final TimelineItemData item;
  final int index;
  final bool isSelected;

  const TimelineItemWidget({
    super.key,
    required this.item,
    required this.index,
    this.isSelected = false,
  });

  @override
  ConsumerState<TimelineItemWidget> createState() => _TimelineItemWidgetState();
}

class _TimelineItemWidgetState extends ConsumerState<TimelineItemWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 400 + (widget.index % 5 * 100)),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;

    final bool isLeft = widget.index % 2 == 0;

    return FadeTransition(
      opacity: _animationController,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: _animationController,
                curve: Curves.easeOutCubic,
              ),
            ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: isLeft
                      ? Padding(
                          padding: const EdgeInsets.only(right: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: _buildDetailContent(
                              theme,
                              CrossAxisAlignment.end,
                            ),
                          ),
                        )
                      : _buildGlassCard(theme),
                ),
                _buildCenterPoint(theme),
                Expanded(
                  child: !isLeft
                      ? Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: _buildDetailContent(
                              theme,
                              CrossAxisAlignment.start,
                            ),
                          ),
                        )
                      : _buildGlassCard(theme),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildDetailContent(
    LoveStoryTheme theme,
    CrossAxisAlignment alignment,
  ) {
    return [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (alignment == CrossAxisAlignment.end) ...[
            Text(
              DateFormat('MMM dd, yyyy • h:mm a').format(widget.item.date),
              style: AppTypography.bodyLarge(
                fontSize: 11,
                color: theme.accentTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.access_time_rounded, size: 12, color: theme.accentColor),
          ] else ...[
            Icon(Icons.access_time_rounded, size: 12, color: theme.accentColor),
            const SizedBox(width: 6),
            Text(
              DateFormat('MMM dd, yyyy • h:mm a').format(widget.item.date),
              style: AppTypography.bodyLarge(
                fontSize: 11,
                color: theme.accentTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      if (widget.item.location != null && widget.item.location!.isNotEmpty) ...[
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (alignment == CrossAxisAlignment.end) ...[
              Flexible(
                child: Text(
                  widget.item.location!,
                  style: AppTypography.bodyMedium(
                    fontSize: 11,
                    color: theme.textColor.withValues(alpha: 0.7),
                  ),
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.location_on_rounded,
                size: 12,
                color: theme.textColor.withValues(alpha: 0.7),
              ),
            ] else ...[
              Icon(
                Icons.location_on_rounded,
                size: 12,
                color: theme.textColor.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  widget.item.location!,
                  style: AppTypography.bodyMedium(
                    fontSize: 11,
                    color: theme.textColor.withValues(alpha: 0.7),
                  ),
                  textAlign: TextAlign.left,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ],
    ];
  }

  Widget _buildCenterPoint(LoveStoryTheme theme) {
    final isSelected = widget.isSelected;
    return SizedBox(
      width: 40,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          width: isSelected ? 14.0 : 10.0,
          height: isSelected ? 14.0 : 10.0,
          decoration: BoxDecoration(
            // The selected memory's dot takes the accent; the rest sit on
            // the line as quiet ink. No glow.
            color: isSelected
                ? theme.accentColor
                : theme.textColor.withValues(alpha: 0.32),
            shape: BoxShape.circle,
            border: Border.all(color: theme.backgroundColor, width: 2),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassCard(LoveStoryTheme theme) {
    return OpenContainer(
      transitionType: ContainerTransitionType.fade,
      closedColor: Colors.transparent,
      openColor: Colors.transparent,
      closedElevation: 0,
      openElevation: 0,
      closedShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      closedBuilder: (context, action) => MergeSemantics(
        child: Semantics(
          button: true,
          child: PressableOpacity(
            onTap: action,
            child: GlassContainer(
              padding: const EdgeInsets.all(12),
              borderRadius: 16,
              opacity: 0.1,
              child: widget.item.isImageCard
                  ? _buildImageContent(theme)
                  : _buildTextContent(theme),
            ),
          ),
        ),
      ),
      openBuilder: (context, action) => MemoryDetailScreen(item: widget.item),
    );
  }

  Widget _buildImageContent(LoveStoryTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              if (widget.item.photoRefs.length > 1)
                Padding(
                  // Room for the prints fanned out behind the cover.
                  padding: const EdgeInsets.only(right: 6, top: 2),
                  child: PhotoFolder(
                    count: widget.item.photoRefs.length,
                    height: 120,
                    photoBuilder: (context, i) => MemoryPhoto(
                      photoRef: widget.item.photoRefs[i],
                      theme: theme,
                      coverLocalPath: i == 0 ? widget.item.imagePath : null,
                    ),
                  ),
                )
              else
                StorageImageBuilder(
                  bucket: StorageBuckets.timeline,
                  storageRef: widget.item.networkImageUrl,
                  localPath: widget.item.imagePath,
                  builder: (context, image, _, _) => Image(
                    image: image ?? _kTimelineFallbackImage,
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 120,
                      width: double.infinity,
                      color: theme.textColor.withValues(alpha: 0.1),
                      child: Icon(
                        Icons.broken_image_rounded,
                        color: theme.textColor.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 8,
                right: 8,
                child: GlassContainer(
                  borderRadius: 12,
                  padding: const EdgeInsets.all(6),
                  blur: 5,
                  child: Text(
                    widget.item.mood,
                    style: AppTypography.body(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.item.title,
          style: AppTypography.bodyLarge(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: theme.textColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          widget.item.description,
          style: AppTypography.bodyMedium(
            fontSize: 11,
            color: theme.secondaryTextColor,
            height: 1.4,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildTextContent(LoveStoryTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.item.title,
                style: AppTypography.bodyLarge(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: theme.textColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(widget.item.mood, style: AppTypography.body(fontSize: 18)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          widget.item.description,
          style: AppTypography.heading(
            fontSize: 13,
            color: theme.textColor.withValues(alpha: 0.7),
            height: 1.5,
          ).copyWith(fontStyle: FontStyle.italic),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
