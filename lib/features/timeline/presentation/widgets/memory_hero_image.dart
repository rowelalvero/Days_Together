import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/timeline/presentation/widgets/memory_photo.dart';

/// Shown while a memory's image is resolving, or when it has none.
const AssetImage kTimelineFallbackImage = AssetImage(
  'assets/images/app_icon.png',
);

/// The darkened background behind [MemoryDetailScreen]'s `SliverAppBar`:
/// the memory's photo, or -- with several -- a swipeable gallery of them
/// with a page indicator. Extracted from the screen's `build()` (Migration
/// audit item 6).
class MemoryHeroImage extends StatefulWidget {
  const MemoryHeroImage({
    super.key,
    required this.theme,
    required this.photoRefs,
    this.coverLocalPath,
  });

  final LoveStoryTheme theme;

  /// The memory's photos, cover first (`TimelineItemData.photoRefs`).
  final List<String> photoRefs;

  /// The device's own copy of the cover, preferred when present.
  final String? coverLocalPath;

  @override
  State<MemoryHeroImage> createState() => _MemoryHeroImageState();
}

class _MemoryHeroImageState extends State<MemoryHeroImage> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.photoRefs;
    Widget photo(int i) => MemoryPhoto(
      photoRef: photos[i],
      theme: widget.theme,
      coverLocalPath: i == 0 ? widget.coverLocalPath : null,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (photos.length <= 1)
          photos.isEmpty
              ? const Image(image: kTimelineFallbackImage, fit: BoxFit.cover)
              : photo(0)
        else
          Semantics(
            label: 'Photo ${_page + 1} of ${photos.length}. Swipe for more.',
            child: PageView.builder(
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => photo(i),
            ),
          ),
        // The scrim keeps the app bar icons readable; it must not swallow
        // the gallery's swipes.
        IgnorePointer(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.7),
                ],
              ),
            ),
          ),
        ),
        if (photos.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < photos.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 18 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: i == _page ? 0.95 : 0.5,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
