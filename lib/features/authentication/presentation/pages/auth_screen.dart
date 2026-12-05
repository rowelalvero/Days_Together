import 'package:days_together/core/ui/material.dart';
import 'package:days_together/core/utils/privacy_policy.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:days_together/features/authentication/presentation/sheets/forgot_password_sheet.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_form_fields.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_header.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_mode_toggle.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_submit_button.dart';
import 'package:days_together/features/authentication/presentation/widgets/google_sign_in_button.dart';
import 'package:days_together/features/authentication/presentation/widgets/or_divider.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/theme/theme_controller.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// The combined sign-in/sign-up screen: email/password auth plus Google
/// sign-in.
///
/// Its ~510-line single-literal `build()` was broken into focused widgets
/// under `presentation/widgets/` (Migration audit item 6) -- this class
/// still owns the form key, text controllers, and the sign-in/sign-up/
/// loading/obscure-password flags, matching how this app's other
/// extracted forms keep state on their own State.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  // Replaced on every Log In / Sign Up switch so the other mode's
  // validation errors don't carry over; the controllers keep what was typed.
  var _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isSignUp = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final session = ref.read(sessionControllerProvider.notifier);

    try {
      if (_isSignUp) {
        final needsConfirmation = await session.signUpWithEmail(
          _emailController.text.trim(),
          _passwordController.text.trim(),
        );
        // Only when an email really was sent (B8).
        if (mounted && needsConfirmation) {
          final theme = ref.read(themeControllerProvider).currentLoveTheme;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Verification link sent. Check your email to activate your account.',
              ),
              backgroundColor: theme.accentColor,
            ),
          );
          setState(() => _isSignUp = false);
        }
      } else {
        // No explicit navigation after this: signing in flips
        // CoupleSession.userId away from null, which the router's
        // single redirect (app_router.dart) picks up via refreshListenable
        // and moves off Routes.auth (no longer a valid `unauthenticated`
        // location) to whatever stage comes next -- replacing the old
        // popUntil-to-root-and-let-AppHome-decide pattern this method's own
        // comment already described; that decision now lives in
        // appRedirect instead of AppHome.
        await session.signInWithEmail(
          _emailController.text.trim(),
          _passwordController.text.trim(),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(SessionController.describeAuthError(e)),
            backgroundColor: LoveStorySemantic.errorFill,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _forgotPassword() async {
    final theme = ref.read(themeControllerProvider).currentLoveTheme;
    final sent = await showForgotPasswordSheet(
      context,
      theme: theme,
      initialEmail: _emailController.text,
    );
    if (!sent || !mounted) return;
    // Worded so it doesn't reveal whether the address has an account.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'If that email has an account, a reset link is on its way.',
        ),
        backgroundColor: theme.accentColor,
      ),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    final session = ref.read(sessionControllerProvider.notifier);

    try {
      // Same reasoning as _submit's email sign-in above: no explicit
      // navigation needed, the redirect handles the transition.
      await session.signInWithGoogle();
    } catch (e) {
      if (e.toString() != 'Sign in aborted by user' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(SessionController.describeAuthError(e)),
            backgroundColor: LoveStorySemantic.errorFill,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeState = ref.watch(themeControllerProvider);
    final theme = themeState.currentLoveTheme;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: themeState.currentGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  AuthHeader(isSignUp: _isSignUp, theme: theme),
                  const SizedBox(height: 40),
                  // Form Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.textColor.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.textColor.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuthModeToggle(
                            isSignUp: _isSignUp,
                            theme: theme,
                            onChanged: (val) => setState(() {
                              _isSignUp = val;
                              _formKey = GlobalKey<FormState>();
                            }),
                          ),
                          const SizedBox(height: 24),
                          AuthFormFields(
                            emailController: _emailController,
                            passwordController: _passwordController,
                            confirmPasswordController:
                                _confirmPasswordController,
                            isSignUp: _isSignUp,
                            obscurePassword: _obscurePassword,
                            obscureConfirmPassword: _obscureConfirmPassword,
                            onTogglePasswordVisibility: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            onToggleConfirmPasswordVisibility: () => setState(
                              () => _obscureConfirmPassword =
                                  !_obscureConfirmPassword,
                            ),
                            onSubmit: _submit,
                            theme: theme,
                          ),
                          if (!_isSignUp)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _isLoading ? null : _forgotPassword,
                                style: TextButton.styleFrom(
                                  foregroundColor: theme.secondaryTextColor,
                                ),
                                child: const Text('Forgot password?'),
                              ),
                            ),
                          SizedBox(height: _isSignUp ? 32 : 16),
                          AuthSubmitButton(
                            isLoading: _isLoading,
                            isSignUp: _isSignUp,
                            onPressed: _submit,
                            theme: theme,
                          ),
                          const SizedBox(height: 24),
                          OrDivider(theme: theme),
                          const SizedBox(height: 24),
                          GoogleSignInButton(
                            isLoading: _isLoading,
                            onPressed: _handleGoogleSignIn,
                            theme: theme,
                          ),
                          const SizedBox(height: 24),
                          // Before any account exists (audit F-19).
                          Text(
                            'Only photos are end-to-end encrypted. See what '
                            'we store and how to delete it.',
                            textAlign: TextAlign.center,
                            style: AppTypography.caption(
                              color: theme.secondaryTextColor,
                            ),
                          ),
                          Center(
                            child: TextButton(
                              onPressed: () => openPrivacyPolicy(context),
                              style: TextButton.styleFrom(
                                foregroundColor: theme.secondaryTextColor,
                              ),
                              child: const Text('Privacy Policy'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
