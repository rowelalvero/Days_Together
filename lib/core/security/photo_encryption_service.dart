import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

/// Encrypts/decrypts photo bytes with AES-256-GCM using the couple's shared
/// photo-encryption key (see `KeyManagementService` for how that key itself
/// is generated and shared between partner devices).
///
/// Each photo gets a fresh random 12-byte nonce, prepended to the
/// ciphertext+tag via [SecretBox.concatenation] -- the couple key is reused
/// across every photo, but nonce reuse under a fixed key is what would break
/// AES-GCM's guarantees, and a fresh random nonce per encryption avoids that.
class PhotoEncryptionService {
  PhotoEncryptionService._();

  static final PhotoEncryptionService instance = PhotoEncryptionService._();

  /// Payloads at or above this size are encrypted/decrypted in a separate
  /// isolate (via [compute]) so a multi-hundred-KB photo doesn't block the
  /// UI thread; smaller payloads run inline to avoid isolate-spawn overhead.
  static const int _isolateThresholdBytes = 32 * 1024;

  Future<Uint8List> encryptBytes(
    Uint8List plaintext,
    Uint8List coupleKeyBytes,
  ) {
    final args = [plaintext, coupleKeyBytes];
    if (plaintext.length >= _isolateThresholdBytes) {
      return compute(_encryptPayload, args);
    }
    return _encryptPayload(args);
  }

  /// Decrypts [ciphertext] with [coupleKeyBytes]. Throws if [ciphertext]
  /// isn't a valid AES-GCM box for this key: a wrong key, or data that was
  /// altered or never encrypted. Callers that display photos use
  /// [decryptForDisplay].
  Future<Uint8List> decryptBytes(
    Uint8List ciphertext,
    Uint8List coupleKeyBytes,
  ) {
    final args = [ciphertext, coupleKeyBytes];
    if (ciphertext.length >= _isolateThresholdBytes) {
      return compute(_decryptPayload, args);
    }
    return _decryptPayload(args);
  }

  /// The bytes to display for a stored photo, or null when there are none
  /// to show: no couple key on this device yet, or bytes that do not
  /// authenticate under it.
  ///
  /// Only a valid AES-GCM box counts (audit F-14). There used to be a
  /// fallback for photos uploaded before encryption shipped (2026-08-23):
  /// anything that decoded as an image was shown as-is. That let anyone who
  /// can write to the couple's storage folder (the partner, or the service
  /// role) put an unauthenticated image on screen as if it were genuine.
  /// Production holds no such photos, so nothing needs the fallback.
  Future<Uint8List?> decryptForDisplay(
    Uint8List stored,
    Uint8List? coupleKeyBytes,
  ) async {
    if (coupleKeyBytes == null) return null;
    try {
      return await decryptBytes(stored, coupleKeyBytes);
    } catch (_) {
      return null;
    }
  }
}

// Top-level so `compute()` can run these in a separate isolate. Args are
// `[dataBytes, coupleKeyBytes]`, both `Uint8List` -- kept as a plain list
// rather than a custom class so isolate message-passing is unambiguous.

Future<Uint8List> _encryptPayload(List<Uint8List> args) async {
  final aesGcm = AesGcm.with256bits();
  final secretBox = await aesGcm.encrypt(
    args[0],
    secretKey: SecretKey(args[1]),
  );
  return secretBox.concatenation();
}

Future<Uint8List> _decryptPayload(List<Uint8List> args) async {
  final aesGcm = AesGcm.with256bits();
  final secretBox = SecretBox.fromConcatenation(
    args[0],
    nonceLength: AesGcm.defaultNonceLength,
    macLength: AesGcm.aesGcmMac.macLength,
  );
  final clearText = await aesGcm.decrypt(
    secretBox,
    secretKey: SecretKey(args[1]),
  );
  return Uint8List.fromList(clearText);
}
