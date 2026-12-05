import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_input_decoration.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_page_frame.dart';
import 'package:days_together/features/authentication/presentation/widgets/primary_action_button.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/theme/theme_controller.dart';

/// Where a password-reset email's link lands (audit F-04). The link has
/// already signed the user in; the router keeps them here until they choose
/// a new password, then moves them on. Back signs out instead.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      // Moves on by itself: the router leaves this stage once it's set.
      await ref
          .read(sessionControllerProvider.notifier)
          .setNewPassword(_passwordController.text);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(SessionController.describeAuthError(e)),
          backgroundColor: LoveStorySemantic.errorFill,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeState = ref.watch(themeControllerProvider);
    final theme = themeState.currentLoveTheme;

    Widget visibility() => IconButton(
      tooltip: _obscure ? 'Show password' : 'Hide password',
      icon: Icon(
        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        color: theme.textColor.withValues(alpha: 0.4),
      ),
      onPressed: () => setState(() => _obscure = !_obscure),
    );

    return AuthPageFrame(
      theme: theme,
      gradient: themeState.currentGradient,
      // Leaving without a new password signs out: they got in only through
      // the link.
      onBack: () => ref.read(sessionControllerProvider.notifier).logout(),
      title: 'Choose a new password',
      subtitle: 'You’ll use it to sign in from now on.',
      bottom: PrimaryActionButton(
        label: _isSaving ? 'Saving…' : 'Save password',
        onPressed: _isSaving ? null : _save,
        theme: theme,
      ),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const ValueKey('new-password'),
                controller: _passwordController,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                style: AppTypography.body(color: theme.textColor),
                decoration: authInputDecoration(
                  label: 'New password',
                  icon: Icons.lock_outline_rounded,
                  theme: theme,
                  suffixIcon: visibility(),
                ),
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'Please enter a new password';
                  }
                  if (val.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('confirm-new-password'),
                controller: _confirmController,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                style: AppTypography.body(color: theme.textColor),
                decoration: authInputDecoration(
                  label: 'Confirm new password',
                  icon: Icons.lock_outline_rounded,
                  theme: theme,
                ),
                validator: (val) => val != _passwordController.text
                    ? 'Passwords do not match'
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
