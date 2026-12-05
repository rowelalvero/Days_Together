import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/shared/models/timeline_model.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/core/storage/storage_url_service.dart';
import 'package:days_together/shared/widgets/glass_container.dart';
import 'package:days_together/features/timeline/presentation/widgets/memory_notes_section.dart';
import 'package:days_together/shared/widgets/storage_image.dart';
import 'package:days_together/shared/widgets/pressable_opacity.dart';

/// Shown while a memory's image is resolving, or when it has none.
const AssetImage _kStorybookFallbackImage = AssetImage(
  'assets/images/app_icon.png',
);

class StorybookView extends ConsumerStatefulWidget {
  final List<TimelineItemData> items;
  final PageController pageController;
  final ValueChanged<int> onPageChanged;

  const StorybookView({
    super.key,
    required this.items,
    required this.pageController,
    required this.onPageChanged,
  });

  @override
  ConsumerState<StorybookView> createState() => _StorybookViewState();
}

class _StorybookViewState extends ConsumerState<StorybookView> {
  double _currentPageValue = 0.0;

  @override
  void initState() {
    super.initState();
    widget.pageController.addListener(_pageScrollListener);
    // Set initial page value if controller already has a value
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.pageController.hasClients) {
        setState(() {
          _currentPageValue = widget.pageController.page ?? 0.0;
        });
      }
    });
  }

  @override
  void dispose() {
    widget.pageController.removeListener(_pageScrollListener);
    super.dispose();
  }

  void _pageScrollListener() {
    if (mounted && widget.pageController.hasClients) {
      setState(() {
        _currentPageValue = widget.pageController.page ?? 0.0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;

    if (widget.items.isEmpty) {
      return Center(
        child: Text(
          'No chapters written yet.',
          style: AppTypography.body(
            color: theme.secondaryTextColor,
            fontSize: 16,
          ),
        ),
      );
    }

    return PageView.builder(
      controller: widget.pageController,
      onPageChanged: widget.onPageChanged,
      itemCount: widget.items.length,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final item = widget.items[index];
        final hasImage = item.imagePath != null || item.networkImageUrl != null;
        final cardTextColor = hasImage ? Colors.white : theme.textColor;
        final cardSecondaryTextColor = hasImage
            ? Colors.white70
            : theme.textColor.withValues(alpha: 0.7);
        final cardMutedTextColor = hasImage
            ? Colors.white54
            : theme.secondaryTextColor;

        // Calculate card scale and translation offset for tactile transition
        double difference = index - _currentPageValue;
        double scale = 1.0 - (difference.abs() * 0.15).clamp(0.0, 0.15);
        double rotation = (difference * -0.05).clamp(-0.05, 0.05);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Immersive blurred background
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: hasImage
                    ? StorageImageBuilder(
                        // Key lives here so AnimatedSwitcher still sees a new
                        // child when the memory changes.
                        key: ValueKey(item.id),
                        bucket: StorageBuckets.timeline,
                        storageRef: item.networkImageUrl,
                        localPath: item.imagePath,
                        builder: (context, image, _, _) => Container(
                          decoration: BoxDecoration(
                            image: DecorationImage(
                              image: image ?? _kStorybookFallbackImage,
                              fit: BoxFit.cover,
                            ),
                          ),
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.55),
                          ),
                        ),
                      )
                    : Container(
                        key: ValueKey(item.id),
                        decoration: BoxDecoration(
                          gradient: themeProvider.currentGradient,
                        ),
                      ),
              ),
            ),

            // Tactile Floating Card
            Center(
              child: Transform.rotate(
                angle: rotation,
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 32,
                    ),
                    child: GlassContainer(
                      width: double.infinity,
                      height: 480,
                      borderRadius: 16,
                      opacity: 0.1,
                      blur: 20,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top details (Mood / Date / Edit)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              GlassContainer(
                                borderRadius: 16,
                                padding: const EdgeInsets.all(10),
                                blur: 5,
                                child: Text(
                                  item.mood,
                                  style: AppTypography.body(fontSize: 22),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    DateFormat(
                                      'MMMM dd, yyyy',
                                    ).format(item.date),
                                    style: AppTypography.bodyLarge(
                                      color: cardTextColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    DateFormat.jm().format(item.date),
                                    style: AppTypography.bodyMedium(
                                      color: cardMutedTextColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Image thumbnail if exists
                          if (hasImage) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: StorageImageBuilder(
                                bucket: StorageBuckets.timeline,
                                storageRef: item.networkImageUrl,
                                localPath: item.imagePath,
                                builder: (context, image, _, _) => Image(
                                  image: image ?? _kStorybookFallbackImage,
                                  height: 160,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],

                          // Title and location
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.display(
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                              color: cardTextColor,
                            ),
                          ),
                          if (item.location != null &&
                              item.location!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 13,
                                  color: cardMutedTextColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.location!,
                                  style: AppTypography.bodyMedium(
                                    color: cardMutedTextColor,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),

                          // Description
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: Text(
                                item.description,
                                style: AppTypography.lora(
                                  fontSize: 15,
                                  color: cardSecondaryTextColor,
                                  height: 1.6,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Comment Count Badge / Action
                          Align(
                            alignment: Alignment.centerRight,
                            child: MergeSemantics(
                              child: Semantics(
                                button: true,
                                child: PressableOpacity(
                                  onTap: () {
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      barrierColor: Colors.transparent,
                                      builder: (context) => DraggableScrollableSheet(
                                        initialChildSize: 0.8,
                                        minChildSize: 0.4,
                                        maxChildSize: 0.95,
                                        builder: (_, controller) =>
                                            GlassContainer(
                                              sheet: true,
                                              borderRadius: 16,
                                              opacity: 0.22,
                                              blur: 25,
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    20,
                                                    10,
                                                    20,
                                                    20,
                                                  ),
                                              child: Column(
                                                children: [
                                                  Container(
                                                    width: 40,
                                                    height: 5,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white24,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Expanded(
                                                    child: SingleChildScrollView(
                                                      controller: controller,
                                                      child: MemoryNotesSection(
                                                        item: item,
                                                        scrollController:
                                                            controller,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                      ),
                                    );
                                  },
                                  child: GlassContainer(
                                    borderRadius: 20,
                                    opacity: 0.15,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.draw_rounded,
                                          size: 16,
                                          color: theme.accentColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${item.comments.length}',
                                          style: AppTypography.bodyLarge(
                                            color: cardTextColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.comments.length == 1
                                              ? 'note'
                                              : 'notes',
                                          style: AppTypography.bodyMedium(
                                            color: cardSecondaryTextColor,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
