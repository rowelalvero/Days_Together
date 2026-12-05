import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The bottom sheet opened by long-pressing a message on [LoveChatScreen],
/// currently offering only "Delete Message". Extracted from the screen's
/// `_showActions` (Migration audit item 6).
///
/// The content of a `showAppBottomSheet`, which supplies the opaque sheet
/// surface, handle and safe area -- no `.show()` static helper.
class ChatMessageActionsSheet extends StatelessWidget {
  const ChatMessageActionsSheet({super.key, required this.onDelete});

  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    // No theme is passed in; read the active one from the app's
    // ThemeExtension (the raw red falls short of 4.5:1 as text).
    final errorText =
        Theme.of(context).extension<LoveStoryTheme>()?.errorTextColor ??
        LoveStorySemantic.errorDefault;
    // The sheet surface, handle and safe area come from showAppBottomSheet.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(
            Icons.delete_outline_rounded,
            color: LoveStorySemantic.errorDefault,
          ),
          title: Text(
            'Delete Message',
            style: AppTypography.body(color: errorText),
          ),
          onTap: () {
            onDelete();
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
