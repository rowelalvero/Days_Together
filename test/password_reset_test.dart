// Password reset (audit F-04): the stage a recovery link puts the session
// in, where the router sends it, and the screens' client-side behavior.
// Nothing here reaches Supabase: every widget test stops at validation, or
// before a request.

import 'package:days_together/app/router/app_router.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/core/network/auth_service.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/authentication/presentation/pages/auth_screen.dart';
import 'package:days_together/features/authentication/presentation/pages/reset_password_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

SessionStage _stage({
  String? userId = 'u1',
  bool passwordRecovery = false,
  bool onboarded = true,
}) => computeSessionStage(
  isInitialized: true,
  userId: userId,
  coupleId: onboarded ? 'c1' : null,
  isCreator: true,
  isPaired: true,
  onboardingCompleted: onboarded,
  startDate: DateTime(2024, 1, 1),
  passwordRecovery: passwordRecovery,
);

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(child: MaterialApp(home: screen)));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the recovery stage', () {
    test('a recovery sign-in must choose a password before anything else', () {
      expect(_stage(passwordRecovery: true), SessionStage.needsNewPassword);
      expect(
        _stage(passwordRecovery: true, onboarded: false),
        SessionStage.needsNewPassword,
      );
      expect(_stage(), SessionStage.ready);
    });

    test('signed out, the flag means nothing', () {
      expect(
        _stage(userId: null, passwordRecovery: true),
        SessionStage.unauthenticated,
      );
    });

    test('the router holds the stage on /reset-password', () {
      expect(
        computeRedirectTarget(
          stage: SessionStage.needsNewPassword,
          here: Routes.home,
        ),
        Routes.resetPassword,
      );
      expect(
        computeRedirectTarget(
          stage: SessionStage.needsNewPassword,
          here: Routes.resetPassword,
        ),
        isNull,
      );
    });

    test('once set, /reset-password is left for home', () {
      expect(
        computeRedirectTarget(
          stage: SessionStage.ready,
          here: Routes.resetPassword,
        ),
        Routes.home,
      );
    });

    test("the link's path is the reset route", () {
      final link = Uri.parse(AuthService.passwordResetRedirect);
      expect(link.scheme, 'daystogether');
      expect(link.path, Routes.resetPassword);
    });
  });

  test('reusing the old password gets a sentence, not a code', () {
    expect(
      authErrorMessage(const AuthException('x', code: 'same_password')),
      contains('current password'),
    );
  });

  group('Forgot password', () {
    testWidgets('is offered when logging in, not when signing up', (
      tester,
    ) async {
      await _pump(tester, const AuthScreen());
      expect(find.text('Forgot password?'), findsOneWidget);

      await tester.tap(find.text('Sign Up'));
      await tester.pumpAndSettle();
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Forgot password?'), findsNothing);
    });

    testWidgets('opens with the typed email and validates it', (tester) async {
      await _pump(tester, const AuthScreen());
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'sam@example.com',
      );
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.text('Reset your password'), findsOneWidget);
      final sheetEmail = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      expect(
        tester.widget<TextFormField>(sheetEmail).controller!.text,
        'sam@example.com',
      );

      await tester.enterText(sheetEmail, 'not-an-email');
      await tester.tap(find.text('Send reset link'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });
  });

  group('ResetPasswordScreen', () {
    testWidgets('asks for the new password twice', (tester) async {
      await _pump(tester, const ResetPasswordScreen());
      expect(find.text('Choose a new password'), findsOneWidget);

      await tester.tap(find.text('Save password'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a new password'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('new-password')), 'abc');
      await tester.tap(find.text('Save password'));
      await tester.pumpAndSettle();
      expect(
        find.text('Password must be at least 8 characters'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'kyoto-2027',
      );
      await tester.enterText(
        find.byKey(const ValueKey('confirm-new-password')),
        'kyoto-2028',
      );
      await tester.tap(find.text('Save password'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
    });
  });
}
