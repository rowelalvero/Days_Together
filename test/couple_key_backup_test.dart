// CoupleKeyBackup (audit F-05): the couple photo key sealed under the
// recovery code's secret half with Argon2id + AES-256-GCM.

import 'dart:convert';
import 'dart:typed_data';

import 'package:days_together/core/security/couple_key_backup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const code = 'ABC123-K7M2-Q9XP-4HTR-W8ZN';
  final key = Uint8List.fromList(List.generate(32, (i) => i * 7 % 256));

  Future<String> seal({String recoveryCode = code, String coupleId = 'c1'}) =>
      CoupleKeyBackup.seal(
        coupleKey: key,
        recoveryCode: recoveryCode,
        coupleId: coupleId,
      );

  group('reading a recovery code', () {
    test('splits the lookup half from the 16-character secret', () {
      expect(CoupleKeyBackup.lookupKeyOf(code), 'ABC123');
      expect(CoupleKeyBackup.secretOf(code), 'K7M2Q9XP4HTRW8ZN');
    });

    test('accepts it typed in lower case or with spaces around it', () {
      expect(
        CoupleKeyBackup.secretOf('  abc123-k7m2-q9xp-4htr-w8zn '),
        'K7M2Q9XP4HTRW8ZN',
      );
    });

    test('rejects anything not shaped like one', () {
      for (final bad in [
        '',
        'ABC123',
        'ABC123-SHORT',
        '-K7M2Q9XP4HTRW8ZN',
        'ABC123-K7M2-Q9XP-4HTR-W8Z!',
        'REC-XYZ',
      ]) {
        expect(CoupleKeyBackup.secretOf(bad), isNull, reason: bad);
      }
    });
  });

  test('the right code opens the backup', () async {
    final backup = await seal();
    expect(
      await CoupleKeyBackup.open(
        backup: backup,
        recoveryCode: code,
        coupleId: 'c1',
      ),
      key,
    );
  });

  test('the backup holds neither the key nor the code', () async {
    final backup = await seal();
    expect(backup, isNot(contains(base64Encode(key))));
    expect(backup, isNot(contains('K7M2')));
    // Two backups of the same key differ (fresh salt and nonce).
    expect(await seal(), isNot(backup));
  });

  test('a wrong code opens nothing', () async {
    final backup = await seal();
    expect(
      await CoupleKeyBackup.open(
        backup: backup,
        recoveryCode: 'ABC123-K7M2-Q9XP-4HTR-W8ZM',
        coupleId: 'c1',
      ),
      isNull,
    );
  });

  test(
    "another couple's backup opens nothing, even with the same code",
    () async {
      final backup = await seal(coupleId: 'c1');
      expect(
        await CoupleKeyBackup.open(
          backup: backup,
          recoveryCode: code,
          coupleId: 'c2',
        ),
        isNull,
      );
    },
  );

  test('an altered backup opens nothing', () async {
    final fields = jsonDecode(await seal()) as Map<String, dynamic>;
    final ct = base64Decode(fields['ct'] as String)..[0] ^= 1;
    fields['ct'] = base64Encode(ct);
    expect(
      await CoupleKeyBackup.open(
        backup: jsonEncode(fields),
        recoveryCode: code,
        coupleId: 'c1',
      ),
      isNull,
    );
  });

  test('a backup asking for weaker key stretching is refused', () async {
    final fields = jsonDecode(await seal()) as Map<String, dynamic>..['m'] = 8;
    expect(
      await CoupleKeyBackup.open(
        backup: jsonEncode(fields),
        recoveryCode: code,
        coupleId: 'c1',
      ),
      isNull,
    );
  });

  test('garbage is not a backup', () async {
    for (final junk in ['', 'not json', '{}', '[1,2]']) {
      expect(
        await CoupleKeyBackup.open(
          backup: junk,
          recoveryCode: code,
          coupleId: 'c1',
        ),
        isNull,
        reason: junk,
      );
    }
  });

  test('sealing with something that is not a recovery code throws', () {
    expect(seal(recoveryCode: 'REC-XYZ'), throwsArgumentError);
  });
}
