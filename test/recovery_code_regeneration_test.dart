// Regression tests for two bugs found in the 2026-11-22 device E2E run
// (docs/testing/e2e-report-2026-11-22.md):
//
// * B2 -- "Regenerate Recovery Code" showed an em dash instead of the new
//   code. NewRecoveryCodeDialog read the code from workspaceControllerProvider,
//   which _CoupleSessionBridge only updates in a post-frame callback -- after
//   the dialog had already built. The code is now returned by
//   regenerateRecoveryCode() and passed to the dialog as a required
//   constructor argument; this pins the return-value half of that contract.
//   (A widget test of the dialog itself is blocked by the documented
//   GoogleFonts-in-tests gap -- see test/app_router_test.dart.)
// * B3 -- a failed users/couples stream was never resubscribed; the retry
//   backoff schedule is pinned here.
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:days_together/core/security/key_management_service.dart';
import 'package:days_together/core/session/couple_session.dart';

import 'fake_couple_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => '.',
        );
  });

  group('CoupleSession.regenerateRecoveryCode', () {
    test('returns the new code and mirrors it into recoveryCode', () async {
      final fake = FakeCoupleService()
        ..regenerateRecoveryCodeResponse = {
          'success': true,
          'recovery_code': 'NEWREC-AAAA-BBBB-CCCC-DDDD',
        };
      final session = CoupleSession(
        coupleService: fake,
        keyManagementService: KeyManagementService.withKeyPair(
          await X25519().newKeyPair(),
        ),
      );
      await Future.delayed(Duration.zero);

      final code = await session.regenerateRecoveryCode();

      expect(code, 'NEWREC-AAAA-BBBB-CCCC-DDDD');
      expect(session.recoveryCode, code);
    });
  });

  group('sessionStreamRetryDelay', () {
    test('backs off exponentially from 1 s and caps at 30 s', () {
      expect(
        [for (var i = 0; i < 8; i++) sessionStreamRetryDelay(i).inSeconds],
        [1, 2, 4, 8, 16, 30, 30, 30],
      );
    });
  });

  group('sessionStreamWasHealthy', () {
    final opened = DateTime(2026, 11, 22, 12);

    test('a stream that failed within a minute was not healthy', () {
      expect(
        sessionStreamWasHealthy(
          opened,
          now: opened.add(const Duration(seconds: 11)),
        ),
        isFalse,
      );
    });

    test('a stream that stayed up for a minute was healthy', () {
      expect(
        sessionStreamWasHealthy(
          opened,
          now: opened.add(const Duration(seconds: 60)),
        ),
        isTrue,
      );
    });
  });
}
