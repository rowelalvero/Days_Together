import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// The couple photo key, wrapped under the couple's recovery code (audit
/// F-05), so losing both phones no longer loses every photo.
///
/// A recovery code is `LOOKUP-XXXX-XXXX-XXXX-XXXX`. The server stores the
/// lookup half in the clear (it finds the couple by it) and only a bcrypt
/// hash of the 16-character secret half, about 83 bits from a 36-character
/// alphabet. Only the secret half goes into the key derivation:
///
///   wrapping key = Argon2id(secret, random 16-byte salt), 19 MiB, 2 passes
///   backup       = AES-256-GCM(couple key), fresh nonce, bound to the
///                  couple id as associated data
///
/// The server keeps the result, so it never holds what opens it. Since
/// 20261206170000 it never sees the secret either: the app makes it
/// ([RecoverySecret]) and sends only a verifier. Codes issued before that
/// were made by the server, so it knew them; getting a new recovery code
/// replaces such a code.
class CoupleKeyBackup {
  CoupleKeyBackup._();

  static const int _version = 1;
  static const int _memoryKiB = 19456;
  static const int _iterations = 2;

  /// The secret half of [recoveryCode], normalised (upper case, no
  /// hyphens), or null when the code isn't shaped like one.
  static String? secretOf(String recoveryCode) {
    final parts = _parts(recoveryCode);
    return parts?.$2;
  }

  /// The lookup half of [recoveryCode], or null when it isn't shaped like
  /// one. Not secret: the server stores it in the clear.
  static String? lookupKeyOf(String recoveryCode) {
    final parts = _parts(recoveryCode);
    return parts?.$1;
  }

  static (String, String)? _parts(String recoveryCode) {
    final clean = recoveryCode.trim().toUpperCase();
    final hyphen = clean.indexOf('-');
    if (hyphen < 1) return null;
    final lookup = clean.substring(0, hyphen);
    final secret = clean.substring(hyphen + 1).replaceAll('-', '');
    final valid = RegExp(r'^[A-Z0-9]+$');
    if (!valid.hasMatch(lookup) ||
        !RegExp(r'^[A-Z0-9]{16}$').hasMatch(secret)) {
      return null;
    }
    return (lookup, secret);
  }

  /// Wraps [coupleKey] under [recoveryCode] for [coupleId]. Throws
  /// [ArgumentError] when the code isn't a recovery code.
  static Future<String> seal({
    required Uint8List coupleKey,
    required String recoveryCode,
    required String coupleId,
  }) async {
    final secret = secretOf(recoveryCode);
    if (secret == null) {
      throw ArgumentError('Not a recovery code');
    }
    final salt = _randomBytes(16);
    final wrappingKey = await _derive(secret, salt);
    final box = await AesGcm.with256bits().encrypt(
      coupleKey,
      secretKey: SecretKey(wrappingKey),
      aad: _aad(coupleId),
    );
    return jsonEncode({
      'v': _version,
      'kdf': 'argon2id',
      'm': _memoryKiB,
      't': _iterations,
      'p': 1,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'ct': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  /// The couple key in [backup], or null when [recoveryCode] doesn't open
  /// it: a wrong or out-of-date code, a backup for another couple, or a
  /// backup that was altered.
  static Future<Uint8List?> open({
    required String backup,
    required String recoveryCode,
    required String coupleId,
  }) async {
    final secret = secretOf(recoveryCode);
    if (secret == null) return null;
    try {
      final fields = jsonDecode(backup) as Map<String, dynamic>;
      if (fields['v'] != _version || fields['kdf'] != 'argon2id') return null;
      // The parameters are fixed for version 1: reading them from the blob
      // would let whoever stored it pick a cost.
      if (fields['m'] != _memoryKiB ||
          fields['t'] != _iterations ||
          fields['p'] != 1) {
        return null;
      }
      final salt = base64Decode(fields['salt'] as String);
      final wrappingKey = await _derive(secret, salt);
      final key = await AesGcm.with256bits().decrypt(
        SecretBox(
          base64Decode(fields['ct'] as String),
          nonce: base64Decode(fields['nonce'] as String),
          mac: Mac(base64Decode(fields['mac'] as String)),
        ),
        secretKey: SecretKey(wrappingKey),
        aad: _aad(coupleId),
      );
      return key.length == 32 ? Uint8List.fromList(key) : null;
    } catch (_) {
      // Malformed JSON, bad base64 or a failed authentication: all mean
      // "this code doesn't open this backup".
      return null;
    }
  }

  static List<int> _aad(String coupleId) =>
      utf8.encode('days-together/couple-key-backup/v$_version|$coupleId');

  /// Argon2id off the UI isolate: it takes a noticeable moment on a phone.
  static Future<List<int>> _derive(String secret, List<int> salt) {
    return Isolate.run(() async {
      final key = await Argon2id(
        parallelism: 1,
        memory: _memoryKiB,
        iterations: _iterations,
        hashLength: 32,
      ).deriveKeyFromPassword(password: secret, nonce: salt);
      return key.extractBytes();
    });
  }

  static List<int> _randomBytes(int length) =>
      SecretKeyData.random(length: length).bytes;
}
