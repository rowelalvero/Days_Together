import 'dart:async';
import 'dart:io';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/features/scrapbook/noteit_controller.dart';
import 'package:days_together/features/scrapbook/noteit_state.dart';
import 'package:days_together/shared/models/noteit_model.dart';
import 'package:days_together/core/storage/storage_url_service.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/shared/widgets/scale_drawing_painter.dart';
import 'package:days_together/shared/widgets/storage_image.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/utils/date_helper.dart';

/// Bento card for the Scrapbook / NoteIt feature on the dashboard.
/// Displays the latest drawing, shared note text, or photo exchanged between partners.
class DoodleNotesBentoCard extends StatefulWidget {
  final LoveStoryTheme theme;

  const DoodleNotesBentoCard({super.key, required this.theme});

  @override
  State<DoodleNotesBentoCard> createState() => _DoodleNotesBentoCardState();
}

class _DoodleNotesBentoCardState extends State<DoodleNotesBentoCard> {
  Timer? _timer;
  final Map<String, bool> _fileExistsCache = {};

  bool _cachedFileExists(String path) =>
      _fileExistsCache.putIfAbsent(path, () => File(path).existsSync());

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatRelativeTime(DateTime dateTime) =>
      DateHelper.formatRelativeTimeLong(dateTime);

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final noteit = ref.watch(noteitControllerProvider);
        final notes = noteit.visibleNotes;
        final latest = notes.isNotEmpty ? notes.first : null;

        String? meta;
        if (latest != null) {
          final senderName = latest.sender == 'you' ? 'You' : 'Partner';
          meta = '$senderName · ${_formatRelativeTime(latest.createdAt)}';
        }
        return DashboardCard(
          onTap: () => context.push(Routes.notes),
          header: DashboardCardHeader(
            icon: Icons.draw_outlined,
            title: 'Scrapbook',
            meta: meta,
            theme: widget.theme,
          ),
          child: _buildNoteItContent(context, noteit),
        );
      },
    );
  }

  Widget _buildNoteItContent(BuildContext context, NoteitState noteit) {
    final notes = noteit.visibleNotes;

    if (notes.isEmpty) {
      return Text(
        'Draw a sketch, write a note or pin a photo for your partner',
        style: AppTypography.body(
          fontSize: 13,
          color: widget.theme.secondaryTextColor,
          height: 1.4,
        ),
      );
    }

    final latest = notes.first;
    Widget canvasContent = const SizedBox.shrink();

    if (latest.type == NoteitType.text) {
      canvasContent = Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: Text(
          latest.content ?? '',
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.lora(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: Colors.white,
            height: 1.4,
          ),
        ),
      );
    } else if (latest.type == NoteitType.drawing) {
      Widget drawingWidget;
      if (latest.imagePath != null && _cachedFileExists(latest.imagePath!)) {
        drawingWidget = Image.file(
          File(latest.imagePath!),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        );
      } else if (latest.imageUrl != null && latest.imageUrl!.isNotEmpty) {
        drawingWidget = StorageImage(
          bucket: StorageBuckets.loveNotes,
          storageRef: latest.imageUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorWidget: (context) =>
              const Icon(Icons.broken_image, size: 24, color: Colors.grey),
        );
      } else {
        drawingWidget = CustomPaint(
          painter: ScaleDrawingPainter(
            colorfulStrokes: NoteitItem.deserializeColorfulStrokes(
              latest.content,
              widget.theme.textColor,
            ),
            color: widget.theme.textColor,
            strokeWidth: 2.5,
          ),
        );
      }
      canvasContent = drawingWidget;
    } else if (latest.type == NoteitType.photo) {
      canvasContent =
          latest.imagePath != null && _cachedFileExists(latest.imagePath!)
          ? Image.file(
              File(latest.imagePath!),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            )
          : latest.imageUrl != null && latest.imageUrl!.isNotEmpty
          ? StorageImage(
              bucket: StorageBuckets.loveNotes,
              storageRef: latest.imageUrl,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorWidget: (context) =>
                  const Icon(Icons.photo_rounded, color: Colors.grey),
            )
          : Center(
              child: Icon(
                Icons.photo_rounded,
                color: widget.theme.textColor.withValues(alpha: 0.6),
                size: 32,
              ),
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1.0,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color:
                  latest.backgroundColor ??
                  widget.theme.textColor.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: widget.theme.textColor.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: canvasContent,
            ),
          ),
        ),
      ],
    );
  }
}
