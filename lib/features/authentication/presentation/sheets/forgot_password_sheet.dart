import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_input_decoration.dart';
import 'package:days_together/features/authentication/presentation/widgets/primary_action_button.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/shared/widgets/app_bottom_sheet.dart';

/// Opens the "forgot password" sheet, starting from what's in the email
/// field. Resolves true once a reset email was requested.
Future<bool> showForgotPasswordSheet(
  BuildContext context, {
  required LoveStoryTheme theme,
  String initialEmail = '',
}) async {
  final sent = await showAppBottomSheet<bool>(
    context: context,
    title: 'Reset your password',
    builder: (_) =>
        ForgotPasswordSheet(theme: theme, initialEmail: initialEmail),
  );
  return sent ?? false;
}

/// Asks for the account's email and sends a link to choose a new password
/// (audit F-04). The link opens the app, which then asks for the new one.
class ForgotPasswordSheet extends ConsumerStatefulWidget {
  const ForgotPasswordSheet({
    super.key,
    required this.theme,
    this.initialEmail = '',
  });

  final LoveStoryTheme theme;
  final String initialEmail;

  @override
  ConsumerState<ForgotPasswordSheet> createState() =>
      _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<ForgotPasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail.trim(),
  );
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_isSending || !_formKey.currentState!.validate()) return;
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionControllerProvider.notifier)
          .sendPasswordReset(_emailController.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = SessionController.describeAuthError(e));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'We’ll email you a link. Open it on this phone to choose a new '
              'password.',
              style: AppTypography.body(color: theme.secondaryTextColor),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.send,
              onFieldSubmitted: (_) => _send(),
              style: AppTypography.body(color: theme.textColor),
              decoration: authInputDecoration(
                label: 'Email',
                icon: Icons.email_outlined,
                theme: theme,
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Please enter your email';
                }
                if (!val.contains('@')) return 'Please enter a valid email';
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: AppTypography.body(
                  fontSize: 13,
                  color: theme.errorTextColor,
                ),
              ),
            ],
            const SizedBox(height: 20),
            PrimaryActionButton(
              label: _isSending ? 'Sending…' : 'Send reset link',
              onPressed: _isSending ? null : _send,
              theme: theme,
            ),
          ],
        ),
      ),
    );
  }
}
