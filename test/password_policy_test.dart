// Password rules (audit F-08): a new password has at least 8 characters,
// the server's messages for a weak or breached one read as sentences, and
// the local auth config keeps the settings production uses (see
// docs/security/manual-actions.md, section 13).

import 'dart:io';

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/network/auth_service.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/authentication/presentation/widgets/auth_form_fields.dart';
import 'package:days_together/features/authentication/presentation/widgets/password_policy.dart';
import 'package:days_together/shared/models/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthWeakPasswordException;

Future<String?> _passwordError(
  WidgetTester tester, {
  required bool isSignUp,
  required String password,
}) async {
  final form = GlobalKey<FormState>();
  final password_ = TextEditingController(text: password);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Form(
            key: form,
            child: AuthFormFields(
              emailController: TextEditingController(text: 'a@b.co'),
              passwordController: password_,
              confirmPasswordController: TextEditingController(text: password),
              isSignUp: isSignUp,
              obscurePassword: true,
              obscureConfirmPassword: true,
              onTogglePasswordVisibility: () {},
              onToggleConfirmPasswordVisibility: () {},
              onSubmit: () {},
              theme: ThemeManager.themes[ThemeType.midnightRose]!,
            ),
          ),
        ),
      ),
    ),
  );
  form.currentState!.validate();
  await tester.pump();
  final shown = find.textContaining('Password must be');
  return shown.evaluate().isEmpty
      ? null
      : (tester.widget<Text>(shown.first).data);
}

void main() {
  test('a new password needs 8 characters', () {
    expect(minPasswordLength, 8);
    expect(validateNewPassword(''), 'Please enter a password');
    expect(
      validateNewPassword('seven77'),
      'Password must be at least 8 characters',
    );
    expect(validateNewPassword('eight888'), isNull);
  });

  testWidgets('signing up enforces it', (tester) async {
    expect(
      await _passwordError(tester, isSignUp: true, password: 'short1'),
      'Password must be at least 8 characters',
    );
    expect(
      await _passwordError(tester, isSignUp: true, password: 'long-enough'),
      isNull,
    );
  });

  testWidgets('signing in does not: older accounts have 6-character '
      'passwords', (tester) async {
    expect(
      await _passwordError(tester, isSignUp: false, password: 'short1'),
      isNull,
    );
    expect(find.text('Please enter a password'), findsNothing);
    expect(find.byType(TextFormField), findsWidgets);
  });

  test('a breached password is named as such', () {
    expect(
      authErrorMessage(
        AuthWeakPasswordException(
          message: 'x',
          statusCode: '422',
          reasons: const ['pwned'],
        ),
      ),
      contains('data breach'),
    );
    expect(
      authErrorMessage(
        AuthWeakPasswordException(
          message: 'x',
          statusCode: '422',
          reasons: const ['length'],
        ),
      ),
      contains('at least 8 characters'),
    );
  });

  test('a password change that needs a recent sign-in says so', () {
    expect(
      authErrorMessage(
        const AuthException('x', code: 'reauthentication_needed'),
      ),
      contains('sign in again'),
    );
  });

  test('the local auth config matches production\'s rules', () {
    // config.toml has CRLF line endings on Windows checkouts.
    final lines = File(
      'supabase/config.toml',
    ).readAsLinesSync().map((l) => l.trim()).toList();
    expect(lines, contains('minimum_password_length = $minPasswordLength'));
    expect(lines, contains('secure_password_change = true'));
  });
}
