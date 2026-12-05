import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/storage/storage_url_service.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/models/timeline_model.dart';
import 'package:days_together/shared/widgets/storage_image.dart';

/// One memory photo from its ref (see [TimelineItemData.photoRefs]): an
/// encrypted Storage path, decrypted and cached by [StorageImage], or a
/// not-yet-uploaded local file. [coverLocalPath] lets the cover prefer the
/// device's own copy (offline, and before the upload echo arrives).
class MemoryPhoto extends StatelessWidget {
  const MemoryPhoto({
    super.key,
    required this.photoRef,
    required this.theme,
    this.coverLocalPath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final String photoRef;
  final LoveStoryTheme theme;
  final String? coverLocalPath;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final isLocal = TimelineItemData.isLocalRef(photoRef);
    return StorageImage(
      bucket: StorageBuckets.timeline,
      storageRef: isLocal ? null : photoRef,
      localPath: isLocal ? photoRef : coverLocalPath,
      fit: fit,
      width: width ?? double.infinity,
      height: height ?? double.infinity,
      errorWidget: (_) => ColoredBox(
        color: theme.textColor.withValues(alpha: 0.08),
        child: Center(
          child: Icon(
            Icons.broken_image_rounded,
            color: theme.textColor.withValues(alpha: 0.25),
          ),
        ),
      ),
    );
  }
}
