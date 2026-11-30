import 'dart:async';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_page_frame.dart';
import 'package:days_together/features/authentication/presentation/widgets/recover_button.dart';
import 'package:days_together/features/authentication/presentation/widgets/recovery_code_input_card.dart';
import 'package:days_together/shared/widgets/safe_loading_dialog.dart';

/// Recovery-code entry screen shown to a user restoring a workspace on a
/// new device.
///
/// Its inline recovery-code card and submit button were extracted into
/// widgets under `presentation/widgets/` (Migration audit item 6) -- this
/// class still owns the form key, code controller, loading/error state,
/// and the recovery flow itself.
class RecoverRelationshipScreen extends ConsumerStatefulWidget {
  const RecoverRelationshipScreen({super.key});

  @override
  ConsumerState<RecoverRelationshipScreen> createState() =>
      _RecoverRelationshipScreenState();
}

class _RecoverRelationshipScreenState
    extends ConsumerState<RecoverRelationshipScreen> {
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  /// Waits for [SessionState.isInitialized] to become true, with a bounded timeout.
  ///
  /// Polls across `await Future.delayed` gaps, so `mounted` must be
  /// re-checked before every `ref.read`: if this screen gets popped mid-poll
  /// (e.g. the recovery flow navigates away for an unrelated reason), the
  /// very next `ref.read` after that would otherwise throw Riverpod's "ref
  /// used after unmount" StateError instead of just returning false to the
  /// caller. `ConsumerState.ref` (a `WidgetRef`) ties its safety directly to
  /// `context.mounted` -- unlike a `Notifier`'s own `Ref`, which additionally
  /// exposes `ref.mounted` for the same purpose, `WidgetRef` has no such
  /// getter, so this State's own `mounted` is the correct check here.
  Future<bool> _waitForInitialization() async {
    const maxWait = Duration(seconds: 20);
    const pollInterval = Duration(milliseconds: 100);
    final deadline = DateTime.now().add(maxWait);

    while (mounted &&
        !ref.read(sessionControllerProvider).isInitialized &&
        DateTime.now().isBefore(deadline)) {
      await Future.delayed(pollInterval);
    }
    if (!mounted) return false;
    return ref.read(sessionControllerProvider).isInitialized;
  }

  Future<void> _handleRecover() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final code = _codeController.text.trim();
    final session = ref.read(sessionControllerProvider.notifier);

    try {
      final success = await session.recoverRelationship(code);
      if (success) {
        // No navigation from here: a successful recovery sets coupleId, and
        // appRedirect (app_router.dart) reacts to that the instant
        // CoupleSession notifies -- to home, /avatar or /genesis, whichever
        // computeSessionStage says. That happens while the loading dialog
        // below is still up, replacing this route. This State stays mounted
        // through the route's exit animation, so a Navigator.pop here used
        // to pop go_router's only remaining page ("popped the last page off
        // of the stack") and red-screen the app; the old pushAndRemoveUntil
        // to AvatarCreationScreen raced the same redirect.
        if (mounted) {
          await SafeLoadingDialog.run<bool>(
            context: context,
            future: _waitForInitialization,
            timeoutSeconds: 25,
            loadingMessage: 'Restoring your workspace...',
            timeoutMessage:
                'Workspace sync timed out. Please restart the app to complete recovery.',
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Invalid recovery code. Please check and try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception:', '').trim();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(themeControllerProvider);
    final theme = themeProvider.currentLoveTheme;

    return AuthPageFrame(
      theme: theme,
      gradient: themeProvider.currentGradient,
      onBack: () => Navigator.pop(context),
      title: 'Recover your workspace',
      subtitle:
          'Enter your recovery code to bring back your shared workspace, '
          'settings, and memories on this device.',
      bottom: RecoverButton(
        isLoading: _isLoading,
        onPressed: _handleRecover,
        theme: theme,
      ),
      children: [
        Form(
          key: _formKey,
          child: RecoveryCodeInputCard(
            controller: _codeController,
            errorMessage: _errorMessage,
            onEdited: () {
              if (_errorMessage != null) setState(() => _errorMessage = null);
            },
            onSubmitted: _handleRecover,
            theme: theme,
          ),
        ),
      ],
    );
  }
}
