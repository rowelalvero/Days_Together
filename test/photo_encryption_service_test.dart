import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:days_together/core/security/photo_encryption_service.dart';

void main() {
  final service = PhotoEncryptionService.instance;

  Uint8List keyOf(int seed) => Uint8List.fromList(List.filled(32, seed));

  group('encryptBytes / decryptBytes', () {
    test('round trip returns the original plaintext', () async {
      final plaintext = Uint8List.fromList(List.generate(500, (i) => i % 256));
      final key = keyOf(1);

      final ciphertext = await service.encryptBytes(plaintext, key);
      final decrypted = await service.decryptBytes(ciphertext, key);

      expect(decrypted, plaintext);
      // Ciphertext must not equal plaintext, and must carry the 12-byte
      // nonce + 16-byte GCM tag overhead on top of the payload length.
      expect(ciphertext, isNot(plaintext));
      expect(ciphertext.length, plaintext.length + 12 + 16);
    });

    test('two encryptions of the same bytes use different nonces', () async {
      final plaintext = Uint8List.fromList([1, 2, 3, 4, 5]);
      final key = keyOf(2);

      final first = await service.encryptBytes(plaintext, key);
      final second = await service.encryptBytes(plaintext, key);

      expect(first, isNot(second));
    });

    test('decrypting with the wrong key throws', () async {
      final plaintext = Uint8List.fromList([9, 9, 9]);
      final ciphertext = await service.encryptBytes(plaintext, keyOf(3));

      expect(
        () => service.decryptBytes(ciphertext, keyOf(4)),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });

    test(
      'large payloads (routed through compute/isolate) round-trip too',
      () async {
        final plaintext = Uint8List.fromList(
          List.generate(64 * 1024, (i) => i % 256),
        );
        final key = keyOf(5);

        final ciphertext = await service.encryptBytes(plaintext, key);
        final decrypted = await service.decryptBytes(ciphertext, key);

        expect(decrypted, plaintext);
      },
    );
  });

  group('decryptForDisplay (audit F-14)', () {
    // A JPEG header plus a few bytes: what someone with write access to the
    // couple's folder could upload without encrypting it.
    final unencryptedImage = Uint8List.fromList([
      0xFF,
      0xD8,
      0xFF,
      0xE0,
      0,
      16,
      0x4A,
      0x46,
      0x49,
      0x46,
      0,
      1,
      1,
      0,
      ...List.filled(64, 7),
    ]);

    test('shows a photo encrypted under the couple key', () async {
      final key = keyOf(7);
      final photo = Uint8List.fromList([1, 2, 3, 4]);
      final stored = await service.encryptBytes(photo, key);

      expect(await service.decryptForDisplay(stored, key), photo);
    });

    test('refuses an image that was never encrypted', () async {
      expect(
        await service.decryptForDisplay(unencryptedImage, keyOf(6)),
        isNull,
      );
    });

    test('refuses a photo whose bytes were altered', () async {
      final key = keyOf(8);
      final stored = await service.encryptBytes(
        Uint8List.fromList(List.filled(40, 9)),
        key,
      );
      stored[stored.length - 20] ^= 0x01;

      expect(await service.decryptForDisplay(stored, key), isNull);
    });

    test("refuses a photo encrypted under another couple's key", () async {
      final stored = await service.encryptBytes(
        Uint8List.fromList([5, 6, 7]),
        keyOf(9),
      );
      expect(await service.decryptForDisplay(stored, keyOf(10)), isNull);
    });

    test('shows nothing before the couple key arrives', () async {
      expect(await service.decryptForDisplay(unencryptedImage, null), isNull);
    });
  });

  test('no plaintext fallback is left in lib/', () {
    final image = File(
      'lib/shared/widgets/storage_image.dart',
    ).readAsStringSync();
    expect(image, contains('decryptForDisplay('));
    expect(image, isNot(contains('_looksLikeImageBytes')));
    final crypto = File(
      'lib/core/security/photo_encryption_service.dart',
    ).readAsStringSync();
    expect(crypto, isNot(contains('tryDecryptBytes')));
  });
}
