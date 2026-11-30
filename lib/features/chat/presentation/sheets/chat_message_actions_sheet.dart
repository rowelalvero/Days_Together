import 'package:days_together/core/ui/material.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/widgets/glass_container.dart';

/// The bottom sheet opened by long-pressing a message on [LoveChatScreen],
/// currently offering only "Delete Message". Extracted from the screen's
/// `_showActions` (Migration audit item 6).
///
/// Shown directly as a `showModalBottomSheet` builder, matching this app's
/// other sheets -- no `.show()` static helper.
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
    return GlassContainer(
      borderRadius: 16,
      opacity: 0.15,
      blur: 20,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: SafeArea(
        child: Column(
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
        ),
      ),
    );
  }
}
