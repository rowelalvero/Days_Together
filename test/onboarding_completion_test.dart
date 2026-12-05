// Regression tests for B10 in docs/testing/e2e-report-2026-11-22.md:
// onboarding completion used to be *inferred* -- from the couple turning
// active, or from any display name (the sign-up trigger's 'New User'
// placeholder counted) -- so both partners were sent home the moment the
// joiner entered the code. The creator skipped the one-time recovery-code
// confirmation, the start date and their name; the joiner skipped name/photo.
//
// Completion now comes only from users.onboarded_couple_id (written by
// completeOnboarding), and the creator stays on the workspace screen until
// the recovery code is acknowledged.
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:days_together/core/constants/profile_defaults.dart';
import 'package:days_together/core/notifications/notification_service.dart';
import 'package:days_together/core/security/key_management_service.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/core/session/session_data_wiper.dart';

import 'fake_couple_service.dart';

class _NoopPushTokens implements PushTokenRegistry {
  @override
  Future<void> register() async {}

  @override
  Future<void> unregister() async {}

  @override
  Future<void> forgetDevice() async {}
}

AuthState _signedIn(String userId) => AuthState(
  AuthChangeEvent.signedIn,
  Session(
    accessToken: 'jwt-$userId',
    tokenType: 'bearer',
    user: User(
      id: userId,
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-01-01T00:00:00Z',
    ),
  ),
);

Future<CoupleSession> _signedInSession(String userId) async {
  final session = CoupleSession(
    coupleService: FakeCoupleService(),
    keyManagementService: KeyManagementService.withKeyPair(
      await X25519().newKeyPair(),
    ),
    pushTokens: _NoopPushTokens(),
    dataWiper: SessionDataWiper(
      clearActivityLog: () async {},
      clearImageCaches: () async {},
      clearSignedUrls: () {},
    ),
    signOut: () async {},
  );
  await Future.delayed(Duration.zero);
  await session.handleAuthChangeForTest(_signedIn(userId));
  return session;
}

Map<String, dynamic> _userRow({
  required String id,
  String? coupleId = 'couple-1',
  String? onboardedCoupleId,
  String displayName = placeholderDisplayName,
}) => {
  'id': id,
  'couple_id': coupleId,
  'display_name': displayName,
  'onboarded_couple_id': onboardedCoupleId,
  'created_at': '2026-11-22T00:00:00Z',
};

Map<String, dynamic> _activeCouple() => {
  'id': 'couple-1',
  'partner_a_id': 'creator',
  'partner_b_id': 'joiner',
  'status': 'active',
  'start_date': null,
};

SessionStage _stage(CoupleSession s, {bool recoveryCodePending = false}) =>
    computeSessionStage(
      isInitialized: true,
      userId: s.userId,
      coupleId: s.coupleId,
      isCreator: s.isCreator,
      isPaired: s.isPaired,
      onboardingCompleted: s.onboardingCompleted,
      startDate: s.startDate,
      recoveryCodePending: recoveryCodePending,
    );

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

  group('onboardingCompleteFromUserRow', () {
    test('complete only when onboarded_couple_id matches couple_id', () {
      expect(
        onboardingCompleteFromUserRow(
          _userRow(id: 'u', onboardedCoupleId: 'couple-1'),
        ),
        isTrue,
      );
      expect(onboardingCompleteFromUserRow(_userRow(id: 'u')), isFalse);
      expect(
        onboardingCompleteFromUserRow(
          _userRow(id: 'u', onboardedCoupleId: 'old-couple'),
        ),
        isFalse,
        reason: 'finishing onboarding for a previous couple does not count',
      );
      expect(
        onboardingCompleteFromUserRow(
          _userRow(id: 'u', coupleId: null, onboardedCoupleId: 'couple-1'),
        ),
        isFalse,
      );
    });

    test('null for a row that predates the column (legacy fallback)', () {
      expect(
        onboardingCompleteFromUserRow({'id': 'u', 'couple_id': 'couple-1'}),
        isNull,
      );
    });
  });

  group('CoupleSession onboarding completion', () {
    test(
      'the joiner is not sent home just because the couple is active',
      () async {
        final session = await _signedInSession('joiner');

        await session.handleUserRowForTest([_userRow(id: 'joiner')]);
        await session.handleCoupleRowForTest([_activeCouple()]);

        expect(
          session.isPaired,
          isTrue,
          reason: 'the fixture really is paired',
        );
        expect(session.onboardingCompleted, isFalse);
        expect(_stage(session), SessionStage.needsAvatar);
      },
    );

    test('a server-recorded completion for this couple is honored', () async {
      final session = await _signedInSession('joiner');

      await session.handleUserRowForTest([
        _userRow(
          id: 'joiner',
          onboardedCoupleId: 'couple-1',
          displayName: 'Jamie',
        ),
      ]);

      expect(session.onboardingCompleted, isTrue);
    });

    test(
      'completeOnboarding survives a users row from before its write',
      () async {
        final session = await _signedInSession('joiner');
        await session.handleUserRowForTest([_userRow(id: 'joiner')]);
        expect(session.onboardingCompleted, isFalse);

        await session.completeOnboarding();
        // e.g. an update to another column, delivered before
        // onboarded_couple_id landed.
        await session.handleUserRowForTest([_userRow(id: 'joiner')]);

        expect(session.onboardingCompleted, isTrue);
      },
    );
  });

  group('computeSessionStage: creator and the one-time recovery code', () {
    test('stays on the workspace while the recovery code is unacknowledged, '
        'even once the partner has joined', () {
      SessionStage stage({required bool pending}) => computeSessionStage(
        isInitialized: true,
        userId: 'creator',
        coupleId: 'couple-1',
        isCreator: true,
        isPaired: true,
        onboardingCompleted: false,
        startDate: null,
        recoveryCodePending: pending,
      );

      expect(stage(pending: true), SessionStage.needsWorkspace);
      expect(stage(pending: false), SessionStage.needsGenesis);
    });
  });
}
