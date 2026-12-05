// The privacy policy (audit F-19): the app links to it before an account
// exists, and the published text keeps the statements the stores and users
// rely on. Changing what the app stores or who sees it should fail here
// until legal/privacy-policy.html says so too.

import 'dart:io';

import 'package:days_together/app/config/app_config.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/authentication/presentation/pages/auth_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('sign-in and sign-up both link to the policy', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AuthScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);

    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
  });

  test('the policy URL is public https', () {
    final uri = Uri.parse(AppConfig.privacyPolicyUrl);
    expect(uri.scheme, 'https');
    expect(uri.host, isNotEmpty);
  });

  group('legal/privacy-policy.html', () {
    final html = File('legal/privacy-policy.html').readAsStringSync();

    test('says plainly what is and is not end-to-end encrypted', () {
      expect(html, contains('Photos are end-to-end encrypted'));
      expect(html, contains('Everything else is not end-to-end encrypted'));
    });

    test('names every outside service the app sends data to', () {
      for (final service in [
        'Supabase',
        'Firebase Cloud Messaging',
        'Crashlytics',
        'Google Sign-In',
        'Google Fonts',
      ]) {
        expect(html, contains(service), reason: service);
      }
    });

    test('promises notifications without content (F-09)', () {
      expect(html, contains('never what was written'));
    });

    test('covers retention, deletion and a contact address', () {
      expect(html, contains('How long we keep it'));
      expect(html, contains('Delete Account'));
      expect(html, contains('mailto:'));
      expect(html, contains('Effective'));
    });
  });
}
