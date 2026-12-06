// RecoverySecret (20261206170000): the recovery code's secret half is made
// on the device, and the server gets only its verifier.

import 'dart:math';

import 'package:days_together/core/security/couple_key_backup.dart';
import 'package:days_together/core/security/recovery_secret.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a secret is 16 characters of A-Z and 0-9', () {
    for (var i = 0; i < 200; i++) {
      expect(RecoverySecret.generate(), matches(RegExp(r'^[A-Z0-9]{16}$')));
    }
  });

  test('secrets differ', () {
    final seen = {for (var i = 0; i < 200; i++) RecoverySecret.generate()};
    expect(seen, hasLength(200));
  });

  test('every character is about equally likely', () {
    final counts = <String, int>{};
    final random = Random(42);
    for (var i = 0; i < 3000; i++) {
      for (final c in RecoverySecret.generate(random).split('')) {
        counts[c] = (counts[c] ?? 0) + 1;
      }
    }
    // 48,000 characters over 36 symbols: about 1,333 each.
    expect(counts, hasLength(36));
    expect(
      counts.values.every((n) => n > 1150 && n < 1520),
      isTrue,
      reason: '$counts',
    );
  });

  test('the verifier is SHA-256 of the tagged secret, in hex, as the server '
      'computes it', () async {
    // Computed independently: Python's hashlib.sha256, and pgcrypto in
    // supabase/tests/023_client_held_recovery_secret.sql.
    const expected =
        '8b576a02c1619b99163715f9c8c9aec704aa9137e43859837025378598acbd49';
    expect(await RecoverySecret.verifierOf('K7M2Q9XP4HTRW8ZN'), expected);
    expect(expected, matches(RegExp(r'^[0-9a-f]{64}$')));
  });

  test('the formatted code reads back into the same halves', () {
    final secret = RecoverySecret.generate();
    final code = RecoverySecret.format('ABC123', secret);
    expect(code, matches(RegExp(r'^ABC123(-[A-Z0-9]{4}){4}$')));
    expect(CoupleKeyBackup.lookupKeyOf(code), 'ABC123');
    expect(CoupleKeyBackup.secretOf(code), secret);
  });
}
