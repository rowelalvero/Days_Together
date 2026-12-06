import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// The secret half of a recovery code, made on this device so the server
/// never sees it (20261206170000; audit F-05 follow-up).
///
/// A recovery code is `LOOKUP-XXXX-XXXX-XXXX-XXXX`. The server makes the
/// lookup half and keeps it in the clear. The app makes the 16-character
/// secret and sends only [verifierOf] it, which the server bcrypts. The
/// couple photo key's backup is sealed under the secret itself
/// ([CoupleKeyBackup]), so nothing the server holds or receives opens it.
class RecoverySecret {
  RecoverySecret._();

  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  static const _length = 16;

  /// A new secret: 16 characters from A-Z and 0-9, about 83 bits, drawn
  /// without bias from the platform's secure random source.
  static String generate([Random? random]) {
    final source = random ?? Random.secure();
    final out = StringBuffer();
    while (out.length < _length) {
      // 252 is the largest multiple of 36 below 256: drop bytes above it so
      // every character is equally likely.
      final byte = source.nextInt(256);
      if (byte < 252) out.write(_alphabet[byte % _alphabet.length]);
    }
    return out.toString();
  }

  /// What the server stores and checks instead of [secret]:
  /// hex(SHA-256('days-together/recovery-verifier/v1|' + secret)). The
  /// server computes the same value (`public.recovery_verifier`) for a full
  /// code sent by an older app.
  static Future<String> verifierOf(String secret) async {
    final hash = await Sha256().hash(
      utf8.encode('days-together/recovery-verifier/v1|$secret'),
    );
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// The code to show the user: the lookup half, then the secret in groups
  /// of four.
  static String format(String lookupKey, String secret) {
    final groups = [
      for (var i = 0; i < secret.length; i += 4)
        secret.substring(i, min(i + 4, secret.length)),
    ];
    return '$lookupKey-${groups.join('-')}';
  }
}
