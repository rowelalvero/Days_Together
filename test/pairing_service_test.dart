// PairingService (audit F-16): pairing and recovery as steps, out of
// CoupleSession. Everything here was unreachable before -- a successful or
// rejected join sat behind CoupleSession's private `_userId`, set only by the
// real Supabase auth listener (see the scope note in pairing_flow_test.dart).

import 'package:cryptography/cryptography.dart';
import 'package:days_together/core/constants/prefs_keys.dart';
import 'package:days_together/core/security/couple_key_backup.dart';
import 'package:days_together/core/security/recovery_secret.dart';
import 'package:days_together/core/security/key_management_service.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/core/session/pairing_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_couple_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCoupleService server;
  late KeyManagementService keys;
  late int partnerTold;
  late PairingService pairing;

  PairingService build({Future<void> Function()? notify}) => PairingService(
    coupleService: server,
    keyManagementService: keys,
    notifyPartnerPaired: notify ?? () async => partnerTold++,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => '.',
        );
    server = FakeCoupleService();
    keys = KeyManagementService.withKeyPair(await X25519().newKeyPair());
    partnerTold = 0;
    pairing = build();
  });

  group('createWorkspace', () {
    test('returns the codes and keeps the couple key, tagged with the new '
        'couple', () async {
      server.createWorkspaceResponse = {
        'couple_id': 'couple-new',
        'pairing_code': 'AB12CD34',
        'recovery_code': 'REC-1',
      };

      final created = await pairing.createWorkspace(keyOwnerId: 'me');

      expect(created.coupleId, 'couple-new');
      expect(created.pairingCode, 'AB12CD34');
      expect(created.recoveryCode, 'REC-1');
      expect(server.lastCreateWorkspacePublicKey, isNotEmpty);
      expect(await keys.loadCoupleKey('me'), hasLength(32));
      // Tagged with this couple: a check for it keeps the key...
      await keys.purgeCoupleKeyIfForDifferentCouple('me', 'couple-new');
      expect(await keys.loadCoupleKey('me'), isNotNull);
      // ...and one for any other couple drops it.
      await keys.purgeCoupleKeyIfForDifferentCouple('me', 'couple-old');
      expect(await keys.loadCoupleKey('me'), isNull);
    });

    test('stores no key when the server refuses', () async {
      server.createWorkspaceError = Exception('offline');

      await expectLater(
        pairing.createWorkspace(keyOwnerId: 'me'),
        throwsException,
      );
      expect(await keys.loadCoupleKey('me'), isNull);
    });
  });

  group('join', () {
    test(
      'a valid code joins, tells the partner and reads the couple',
      () async {
        server.joinWithCodeResponse = {
          'success': true,
          'couple_id': 'couple-1',
          'partner_id': 'creator-1',
        };
        server.coupleRow = {'start_date': '2024-02-14', 'story_title': 'Us'};

        final joined = await pairing.join('AB12CD34', userId: 'me');

        expect(joined.coupleId, 'couple-1');
        expect(joined.partnerId, 'creator-1');
        expect(joined.couple?['story_title'], 'Us');
        expect(server.lastJoinCode, 'AB12CD34');
        expect(server.lastJoinPublicKey, isNotEmpty);
        expect(partnerTold, 1);
      },
    );

    test('a refused code throws the reason and tells nobody', () async {
      server.joinWithCodeResponse = {
        'success': false,
        'error_code': 'CODE_EXPIRED',
      };

      await expectLater(
        pairing.join('AB12CD34', userId: 'me'),
        throwsA(
          predicate((e) => e.toString().contains('That code has expired')),
        ),
      );
      expect(partnerTold, 0);
    });

    test('a failed notification does not undo the join', () async {
      server.joinWithCodeResponse = {
        'success': true,
        'couple_id': 'couple-1',
        'partner_id': 'creator-1',
      };
      pairing = build(notify: () async => throw Exception('push down'));

      final joined = await pairing.join('AB12CD34', userId: 'me');
      expect(joined.coupleId, 'couple-1');
    });
  });

  group('recover', () {
    test('an accepted code returns the couple', () async {
      server.recoverWithCodeResponse = {
        'success': true,
        'couple_id': 'couple-9',
      };
      expect(await pairing.recover('REC-1', keyOwnerId: 'me'), 'couple-9');
      expect(server.lastRecoverPublicKey, isNotEmpty);
    });

    test('a wrong code returns null', () async {
      server.recoverWithCodeResponse = {
        'success': false,
        'error_code': 'INVALID_CODE',
      };
      expect(await pairing.recover('WRONG', keyOwnerId: 'me'), isNull);
    });

    test('a locked account says how long to wait', () async {
      final now = DateTime.utc(2026, 12, 6, 12);
      server.recoverWithCodeResponse = {
        'success': false,
        'error_code': 'COUPLE_LOCKED',
        'retry_after': now.add(const Duration(minutes: 4)).toIso8601String(),
      };
      await expectLater(
        pairing.recover('REC-1', keyOwnerId: 'me', now: now),
        throwsA(predicate((e) => e.toString().contains('in 4 minutes'))),
      );
    });
  });

  group('refreshPairingCode', () {
    test('returns a new code', () async {
      server.getOrRotatePairingCodeResponse = {
        'success': true,
        'pairing_code': 'NEW12345',
      };
      expect(await pairing.refreshPairingCode(forceRotate: true), 'NEW12345');
    });

    test('returns null, not a blank code, when none came back', () async {
      server.getOrRotatePairingCodeResponse = {
        'success': true,
        'pairing_code': '',
      };
      expect(await pairing.refreshPairingCode(), isNull);
      server.getOrRotatePairingCodeResponse = {'success': false};
      expect(await pairing.refreshPairingCode(), isNull);
    });
  });

  test('regenerateRecoveryCode returns the new code', () async {
    server.regenerateRecoveryCodeResponse = {
      'success': true,
      'recovery_code': 'REC-2',
    };
    expect(await pairing.regenerateRecoveryCode(), 'REC-2');
  });

  group('photo key backup (audit F-05)', () {
    const code = 'ABC123-K7M2-Q9XP-4HTR-W8ZN';

    test(
      'creating a workspace backs the key up under its recovery code',
      () async {
        server.createWorkspaceResponse = {
          'couple_id': 'couple-1',
          'pairing_code': 'AB12CD34',
          'recovery_code': code,
        };
        await pairing.createWorkspace(keyOwnerId: 'me');

        expect(server.keyBackupLookupKey, 'ABC123');
        final key = await keys.loadCoupleKey('me');
        expect(
          await CoupleKeyBackup.open(
            backup: server.keyBackup!,
            recoveryCode: code,
            coupleId: 'couple-1',
          ),
          key,
        );
      },
    );

    test('a failed backup does not fail the workspace', () async {
      server.createWorkspaceResponse = {
        'couple_id': 'couple-1',
        'pairing_code': 'AB12CD34',
        'recovery_code': code,
      };
      server.keyBackupError = Exception('offline');
      final created = await pairing.createWorkspace(keyOwnerId: 'me');
      expect(created.coupleId, 'couple-1');
      expect(await keys.loadCoupleKey('me'), isNotNull);
    });

    test(
      'a new recovery code makes a new backup when this phone has the key',
      () async {
        await keys.storeCoupleKey(
          'me',
          Uint8List.fromList(List.filled(32, 9)),
          coupleId: 'couple-1',
        );
        server.regenerateRecoveryCodeResponse = {'recovery_code': code};

        await pairing.regenerateRecoveryCode(
          keyOwnerId: 'me',
          coupleId: 'couple-1',
        );
        expect(server.keyBackupLookupKey, 'ABC123');
      },
    );

    test('...and none when it does not', () async {
      server.regenerateRecoveryCodeResponse = {'recovery_code': code};
      await pairing.regenerateRecoveryCode(
        keyOwnerId: 'me',
        coupleId: 'couple-1',
      );
      expect(server.keyBackup, isNull);
    });

    Future<Uint8List> backUp() async {
      final key = Uint8List.fromList(List.generate(32, (i) => i));
      server.keyBackup = await CoupleKeyBackup.seal(
        coupleKey: key,
        recoveryCode: code,
        coupleId: 'couple-1',
      );
      return key;
    }

    test('a new phone unlocks the key with the recovery code', () async {
      final key = await backUp();
      expect(
        await pairing.restoreKey(code, keyOwnerId: 'me', coupleId: 'couple-1'),
        PhotoKeyRestore.restored,
      );
      expect(await keys.loadCoupleKey('me'), key);
      // Tagged with the couple, like every other stored key.
      await keys.purgeCoupleKeyIfForDifferentCouple('me', 'couple-1');
      expect(await keys.loadCoupleKey('me'), key);
    });

    test('a wrong code unlocks nothing', () async {
      await backUp();
      expect(
        await pairing.restoreKey(
          'ABC123-AAAA-BBBB-CCCC-DDDD',
          keyOwnerId: 'me',
          coupleId: 'couple-1',
        ),
        PhotoKeyRestore.wrongCode,
      );
      expect(await keys.loadCoupleKey('me'), isNull);
    });

    test('a key already on the phone is never replaced', () async {
      await backUp();
      final mine = Uint8List.fromList(List.filled(32, 1));
      await keys.storeCoupleKey('me', mine, coupleId: 'couple-1');
      expect(
        await pairing.restoreKey(code, keyOwnerId: 'me', coupleId: 'couple-1'),
        PhotoKeyRestore.alreadyHeld,
      );
      expect(await keys.loadCoupleKey('me'), mine);
    });

    test('no backup, or no connection, says so', () async {
      expect(
        await pairing.restoreKey(code, keyOwnerId: 'me', coupleId: 'couple-1'),
        PhotoKeyRestore.noBackup,
      );
      expect(await pairing.hasKeyBackup(), isFalse);
      server.keyBackupError = Exception('offline');
      expect(
        await pairing.restoreKey(code, keyOwnerId: 'me', coupleId: 'couple-1'),
        PhotoKeyRestore.unavailable,
      );
      expect(await pairing.hasKeyBackup(), isNull);
    });

    test('recovering with the code restores the key too', () async {
      final key = await backUp();
      server.recoverWithCodeResponse = {
        'success': true,
        'couple_id': 'couple-1',
      };
      expect(await pairing.recover(code, keyOwnerId: 'me'), 'couple-1');
      expect(await keys.loadCoupleKey('me'), key);
    });
  });

  group('the recovery secret stays on the device (20261206170000)', () {
    test(
      'creating sends a verifier and builds the code from the lookup half',
      () async {
        server.createWorkspaceResponse = {
          'couple_id': 'couple-1',
          'pairing_code': 'AB12CD34',
          'recovery_lookup_key': 'XYZ789',
        };
        final created = await pairing.createWorkspace(keyOwnerId: 'me');

        expect(
          created.recoveryCode,
          matches(RegExp(r'^XYZ789(-[A-Z0-9]{4}){4}$')),
        );
        final secret = CoupleKeyBackup.secretOf(created.recoveryCode)!;
        expect(
          server.lastCreateVerifier,
          await RecoverySecret.verifierOf(secret),
        );
        expect(server.lastCreateVerifier, isNot(contains(secret)));
        // The photo key's backup opens with the code shown to the user.
        expect(server.keyBackupLookupKey, 'XYZ789');
        expect(
          await CoupleKeyBackup.open(
            backup: server.keyBackup!,
            recoveryCode: created.recoveryCode,
            coupleId: 'couple-1',
          ),
          await keys.loadCoupleKey('me'),
        );
      },
    );

    test('regenerating does the same, with a fresh secret', () async {
      server.regenerateRecoveryCodeResponse = {
        'success': true,
        'recovery_lookup_key': 'NEW456',
      };
      final first = await pairing.regenerateRecoveryCode();
      final second = await pairing.regenerateRecoveryCode();
      expect(first, startsWith('NEW456-'));
      expect(
        server.lastRegenerateVerifier,
        await RecoverySecret.verifierOf(CoupleKeyBackup.secretOf(second)!),
      );
      expect(
        CoupleKeyBackup.secretOf(first),
        isNot(CoupleKeyBackup.secretOf(second)),
      );
    });

    test('recovering sends only the lookup half and the verifier', () async {
      const code = 'ABC123-K7M2-Q9XP-4HTR-W8ZN';
      server.recoverWithCodeResponse = {'success': true, 'couple_id': 'c1'};

      expect(await pairing.recover(code, keyOwnerId: 'me'), 'c1');
      expect(server.recoverCalls, hasLength(1));
      expect(server.recoverCalls.single.code, 'ABC123');
      expect(
        server.recoverCalls.single.verifier,
        await RecoverySecret.verifierOf('K7M2Q9XP4HTRW8ZN'),
      );
    });

    test('an old code is sent whole only when the server asks', () async {
      const code = 'ABC123-K7M2-Q9XP-4HTR-W8ZN';
      server.recoverResponses.add({
        'success': false,
        'error_code': 'FULL_CODE_REQUIRED',
      });
      server.recoverWithCodeResponse = {'success': true, 'couple_id': 'c1'};

      expect(await pairing.recover(code, keyOwnerId: 'me'), 'c1');
      expect(server.recoverCalls.map((c) => c.code), ['ABC123', code]);
      expect(server.recoverCalls.last.verifier, isNull);
    });

    test('a wrong code is not retried whole', () async {
      server.recoverWithCodeResponse = {
        'success': false,
        'error_code': 'INVALID_CODE',
      };
      expect(
        await pairing.recover('ABC123-K7M2-Q9XP-4HTR-W8ZN', keyOwnerId: 'me'),
        isNull,
      );
      expect(server.recoverCalls, hasLength(1));
    });

    test('something not shaped like a code is sent as typed', () async {
      server.recoverWithCodeResponse = {
        'success': false,
        'error_code': 'INVALID_CODE',
      };
      await pairing.recover('nonsense', keyOwnerId: 'me');
      expect(server.recoverCalls.single, (code: 'nonsense', verifier: null));
    });
  });

  test('CoupleSession takes on a joined couple and mirrors it', () async {
    final session = CoupleSession(
      coupleService: server,
      keyManagementService: keys,
    );
    // Let the constructor's load of saved state finish, as it has long
    // before anyone joins in the app.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await session.applyJoinedCouple(
      const JoinedCouple(
        coupleId: 'couple-1',
        partnerId: 'creator-1',
        couple: {
          'start_date': '2024-02-14T00:00:00.000Z',
          'start_time_hour': 19,
          'start_time_minute': 30,
          'story_title': 'Kyoto',
        },
      ),
    );

    expect(session.coupleId, 'couple-1');
    expect(session.partnerId, 'creator-1');
    expect(session.isPaired, isTrue);
    expect(session.startDate, DateTime.utc(2024, 2, 14));
    expect(session.storyTitle, 'Kyoto');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefsKeys.coupleId), 'couple-1');
    expect(prefs.getString(PrefsKeys.partnerId), 'creator-1');
    expect(prefs.getBool(PrefsKeys.isPaired), isTrue);
    expect(prefs.getInt(PrefsKeys.relationshipStartHour), 19);
    expect(prefs.getString(PrefsKeys.storyTitle), 'Kyoto');
  });
}
