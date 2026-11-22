// Regression tests for B5 and B6 in docs/testing/e2e-report-2026-11-22.md --
// both about the partner who *stays* when the other unlinks.
//
// B5: the server deletes a leaver's wrapped couple key
// (remove_stale_couple_key_exchanges_on_unlink), but the remaining device
// still remembered having wrapped for them and skipped the re-wrap when they
// recovered back in -- their photos stayed undecryptable until both apps were
// restarted.
//
// B6: the session kept the last non-null pairing_code forever, so after an
// unlink the remaining partner was shown a dead code to share.
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:days_together/core/constants/prefs_keys.dart';
import 'package:days_together/core/security/key_management_service.dart';
import 'package:days_together/core/session/couple_key_exchange.dart';
import 'package:days_together/core/session/couple_session.dart';

const _me = 'remaining-partner';
const _partner = 'leaving-partner';
const _couple = 'couple-1';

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

  group('CoupleKeyExchange: the partner leaves and comes back (B5)', () {
    test(
      'wraps the couple key for them again after partnerChanged()',
      () async {
        final myPair = await X25519().newKeyPair();
        final partnerPair = await X25519().newKeyPair();
        final partnerPub = base64Encode(
          (await partnerPair.extractPublicKey()).bytes,
        );
        final keys = KeyManagementService.withKeyPair(myPair);
        await keys.storeCoupleKey(
          _me,
          await keys.generateCoupleKey(),
          coupleId: _couple,
        );
        final stored = <String>[];
        final exchange = CoupleKeyExchange(
          identity: () => (userId: _me, partnerId: _partner, coupleId: _couple),
          keyManagementService: keys,
          loadPartnerPublicKey: (_) async => partnerPub,
          storeWrappedKey: (recipient, _) async => stored.add(recipient),
        );

        await exchange.wrapForPartnerIfHeld(_partner);
        await exchange.wrapForPartnerIfHeld(_partner);
        expect(stored, [
          _partner,
        ], reason: 'repeat observations of the same partner are deduplicated');

        // Unlink deletes their wrapped key server-side; the session reports
        // the identity change (-> null, then back) as partnerChanged().
        exchange.partnerChanged();
        await exchange.wrapForPartnerIfHeld(_partner);

        expect(stored, [_partner, _partner]);
      },
    );
  });

  group('CoupleSession pairing code mirror (B6)', () {
    test('a code the server cleared is cleared locally too', () async {
      final session = CoupleSession();
      await Future.delayed(Duration.zero);

      await session.handleCoupleRowForTest([
        {
          'id': _couple,
          'partner_a_id': _partner,
          'partner_b_id': _me,
          'status': 'waiting',
          'pairing_code': 'ABCD1234',
        },
      ]);
      expect(session.coupleCode, 'ABCD1234', reason: 'fixture sanity');

      await session.handleCoupleRowForTest([
        {
          'id': _couple,
          'partner_a_id': null,
          'partner_b_id': _me,
          'status': 'active',
          'pairing_code': null,
        },
      ]);

      expect(session.coupleCode, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PrefsKeys.coupleCode), isNull);
    });
  });
}
