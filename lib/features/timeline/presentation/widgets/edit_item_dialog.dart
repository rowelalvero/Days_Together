import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/features/timeline/presentation/widgets/edit_item_app_bar.dart';
import 'package:days_together/features/timeline/presentation/widgets/edit_item_date_time_section.dart';
import 'package:days_together/features/timeline/presentation/widgets/edit_item_delete_button.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/features/timeline/presentation/widgets/memory_photo.dart';
import 'package:days_together/shared/widgets/attachment_upload.dart';
import 'package:days_together/features/timeline/presentation/widgets/edit_item_mood_selector.dart';
import 'package:days_together/features/timeline/presentation/widgets/edit_item_text_field.dart';
import 'package:days_together/features/timeline/timeline_controller.dart';
import 'package:days_together/shared/models/timeline_model.dart';
import 'package:days_together/shared/widgets/wheel_picker.dart';

/// The full-screen "edit this memory" dialog opened from
/// [MemoryDetailScreen]. Its `_buildX` methods were extracted into
/// `EditItem*` widgets under this same directory (Migration audit item 6)
/// -- this class still owns all the form state (text controllers, mood,
/// date/time, the freshly-picked image path) and the save/delete/pick
/// actions, matching how this app's other extracted forms keep state on
/// the screen/dialog's own State.
class EditItemDialog extends ConsumerStatefulWidget {
  final TimelineItemData item;

  const EditItemDialog({super.key, required this.item});

  @override
  ConsumerState<EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends ConsumerState<EditItemDialog> {
  late TextEditingController _titleController;
  final _titleFocus = FocusNode();
  // Shown under the title field when saving without one (was a silent no-op).
  String? _titleError;
  late TextEditingController _descriptionController;
  late TextEditingController _locationController;

  /// The memory's photos, cover first: Storage paths it already has plus
  /// any newly picked local files. Seeded in initState.
  late final List<String> _photos = List.of(widget.item.photoRefs);
  bool _isSaving = false;
  late String _selectedMood;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.item.title);
    _descriptionController = TextEditingController(
      text: widget.item.description,
    );
    _locationController = TextEditingController(
      text: widget.item.location ?? '',
    );
    _selectedMood = widget.item.mood;
    _selectedDate = widget.item.date;
    _selectedTime = TimeOfDay.fromDateTime(widget.item.date);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _titleFocus.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(gradient: themeProvider.currentGradient),
        child: SafeArea(
          child: Column(
            children: [
              EditItemAppBar(
                theme: theme,
                isSaving: _isSaving,
                onSave: _saveChanges,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PHOTOS',
                        style: AppTypography.caption(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.secondaryTextColor,
                        ).copyWith(letterSpacing: 1.2),
                      ),
                      const SizedBox(height: 10),
                      AttachmentUpload(
                        items: _photos,
                        max: TimelineItemData.maxPhotos,
                        theme: theme,
                        enabled: !_isSaving,
                        onAdd: _addPhotos,
                        onRemove: (i) => setState(() => _photos.removeAt(i)),
                        thumbnailBuilder: (context, photo, i) => MemoryPhoto(
                          photoRef: photo,
                          theme: theme,
                          // The device's own copy of the original cover.
                          coverLocalPath:
                              photo == widget.item.photoRefs.firstOrNull
                              ? widget.item.imagePath
                              : null,
                        ),
                      ),
                      const SizedBox(height: 32),
                      EditItemDateTimeSection(
                        theme: theme,
                        selectedDate: _selectedDate,
                        selectedTime: _selectedTime,
                        onDateTap: () => _pickDate(context),
                        onTimeTap: () => _pickTime(context),
                      ),
                      const SizedBox(height: 32),
                      EditItemMoodSelector(
                        theme: theme,
                        selectedMood: _selectedMood,
                        onMoodSelected: (m) =>
                            setState(() => _selectedMood = m),
                      ),
                      const SizedBox(height: 32),
                      EditItemTextField(
                        label: 'Title',
                        controller: _titleController,
                        theme: theme,
                        maxLines: 1,
                        focusNode: _titleFocus,
                        errorText: _titleError,
                        onChanged: (_) {
                          if (_titleError != null) {
                            setState(() => _titleError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      EditItemTextField(
                        label: 'Where did it happen?',
                        controller: _locationController,
                        theme: theme,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 24),
                      EditItemTextField(
                        label: 'Story',
                        controller: _descriptionController,
                        theme: theme,
                        maxLines: 6,
                      ),
                      const SizedBox(height: 40),
                      EditItemDeleteButton(
                        theme: theme,
                        onConfirmedDelete: _confirmedDelete,
                      ),
                      const SizedBox(height: 96),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showWheelDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showWheelTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _confirmedDelete() async {
    await ref
        .read(timelineControllerProvider.notifier)
        .deleteTimelineItem(widget.item.id);
    if (mounted) {
      Navigator.pop(context); // Pop the Edit dialog
      Navigator.pop(context); // Pop the Detail screen
    }
  }

  /// Fills the remaining photo slots from the gallery (multi-select).
  Future<void> _addPhotos() async {
    final room = TimelineItemData.maxPhotos - _photos.length;
    if (room <= 0) return;
    final picked = await ref
        .read(timelineControllerProvider.notifier)
        .pickImages(context, max: room);
    if (!mounted || picked.isEmpty) return;
    setState(() => _photos.addAll(picked.take(room)));
  }

  Future<void> _saveChanges() async {
    if (_titleController.text.trim().isEmpty) {
      setState(() => _titleError = 'Give this memory a title');
      _titleFocus.requestFocus();
      return;
    }
    setState(() => _isSaving = true);
    final combinedDate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    final updated = widget.item.copyWith(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      location: _locationController.text.trim().isEmpty
          ? null
          : _locationController.text.trim(),
      photoUrls: List.of(_photos),
      // The local copy only while it still is the cover.
      imagePath: _photos.isEmpty
          ? null
          : TimelineItemData.isLocalRef(_photos.first)
          ? _photos.first
          : _photos.first == widget.item.photoRefs.firstOrNull
          ? widget.item.imagePath
          : null,
      mood: _selectedMood,
      date: combinedDate,
    );
    final result = await ref
        .read(timelineControllerProvider.notifier)
        .updateTimelineItem(widget.item.id, updated);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    switch (result) {
      case MemorySaveResult.saved:
        Navigator.pop(context);
      case MemorySaveResult.conflict:
        // The detail screen behind already shows the newer version.
        Navigator.pop(context);
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'This memory changed on another device, so your edit wasn’t '
              'saved. Here’s the latest version.',
            ),
          ),
        );
      case MemorySaveResult.failed:
        // Stay open: nothing typed is lost.
        setState(() => _isSaving = false);
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Couldn’t save your changes. Check your connection and try again.',
            ),
          ),
        );
    }
  }
}
