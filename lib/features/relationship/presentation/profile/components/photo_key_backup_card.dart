import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/session/pairing_service.dart'
    show PhotoKeyRestore;
import 'package:days_together/features/relationship/session_controller.dart';

/// The couple photo key's backup under the recovery code (audit F-05).
///
/// On a phone that holds the key, it says whether the key is backed up and,
/// if not, how to back it up (a new recovery code makes the backup). On a
/// phone without the key -- a new phone, or a reinstall -- it unlocks the
/// photos with the recovery code.
class PhotoKeyBackupCard extends ConsumerStatefulWidget {
  const PhotoKeyBackupCard({super.key, required this.theme});

  final LoveStoryTheme theme;

  @override
  ConsumerState<PhotoKeyBackupCard> createState() => _PhotoKeyBackupCardState();
}

class _PhotoKeyBackupCardState extends ConsumerState<PhotoKeyBackupCard> {
  late Future<({bool held, bool? backedUp})> _status;
  final _code = TextEditingController();
  bool _unlocking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _status = ref.read(sessionControllerProvider.notifier).loadPhotoKeyStatus();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _reload() {
    _status = ref.read(sessionControllerProvider.notifier).loadPhotoKeyStatus();
  }

  Future<void> _unlock() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _unlocking = true;
      _error = null;
    });
    final result = await ref
        .read(sessionControllerProvider.notifier)
        .restorePhotoKey(code);
    if (!mounted) return;
    setState(() {
      _unlocking = false;
      _error = switch (result) {
        PhotoKeyRestore.restored || PhotoKeyRestore.alreadyHeld => null,
        PhotoKeyRestore.wrongCode =>
          'That code doesn\'t unlock your photos. Check it, or use your '
              'newest recovery code.',
        PhotoKeyRestore.noBackup =>
          'There\'s no backup for this recovery code. Your partner\'s phone '
              'can still share the key once they open the app.',
        PhotoKeyRestore.unavailable =>
          'Couldn\'t reach the server. Check your connection and try again.',
      };
      if (_error == null) {
        _code.clear();
        _reload();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return FutureBuilder<({bool held, bool? backedUp})>(
      future: _status,
      builder: (context, snapshot) {
        final status = snapshot.data;
        if (status == null) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: status.held
                  ? theme.textColor.withValues(alpha: 0.15)
                  : theme.accentColor,
              width: status.held ? 1 : 2,
            ),
          ),
          child: status.held
              ? _backupStatus(theme, status.backedUp)
              : _unlockForm(theme),
        );
      },
    );
  }

  Widget _heading(LoveStoryTheme theme, IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: theme.textColor, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body(
              color: theme.textColor,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _note(LoveStoryTheme theme, String text) {
    return Text(
      text,
      style: AppTypography.body(
        color: theme.textColor.withValues(alpha: 0.7),
        fontSize: 13,
      ),
    );
  }

  Widget _backupStatus(LoveStoryTheme theme, bool? backedUp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          theme,
          backedUp == false
              ? Icons.cloud_off_rounded
              : Icons.cloud_done_rounded,
          backedUp == false ? 'Your photos aren\'t backed up' : 'Photo backup',
        ),
        const SizedBox(height: 12),
        _note(theme, switch (backedUp) {
          true =>
            'If you both lose your phones, your recovery code unlocks your '
                'photos on a new one. Keep it somewhere safe.',
          false =>
            'If you both lose your phones, your photos can\'t be opened '
                'again. Get a new recovery code below to back them up.',
          null => 'Couldn\'t check your backup right now.',
        }),
      ],
    );
  }

  Widget _unlockForm(LoveStoryTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(theme, Icons.lock_outline_rounded, 'Unlock your photos'),
        const SizedBox(height: 12),
        _note(
          theme,
          'This phone can\'t open your photos yet. Enter your recovery code, '
          'or wait for your partner to open the app.',
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('photo-key-recovery-code'),
          controller: _code,
          enabled: !_unlocking,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          style: AppTypography.bodyMono(color: theme.textColor, fontSize: 15),
          decoration: InputDecoration(
            labelText: 'Recovery code',
            hintText: 'ABC123-XXXX-XXXX-XXXX-XXXX',
            errorText: _error,
            errorMaxLines: 3,
          ),
          onSubmitted: (_) => _unlock(),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _unlocking ? null : _unlock,
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.accentColor,
              foregroundColor: theme.onAccentColor,
            ),
            child: Text(
              _unlocking ? 'Unlocking…' : 'Unlock photos',
              style: AppTypography.button(fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}
