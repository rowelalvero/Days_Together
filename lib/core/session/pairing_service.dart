import 'package:flutter/foundation.dart';

import 'package:days_together/core/network/couple_service.dart';
import 'package:days_together/core/security/couple_key_backup.dart';
import 'package:days_together/core/security/key_management_service.dart';
import 'package:days_together/core/security/recovery_secret.dart';

/// Pairing and recovery, as steps rather than session state (audit F-16).
///
/// [CoupleSession] used to do all of this inline: mint keys, call the RPCs,
/// store the couple key, read the couple row, and turn error codes into
/// messages -- interleaved with its own fields and SharedPreferences writes.
/// This class does the steps and returns what happened; the session keeps
/// deciding what that means for its state. It holds no state of its own and
/// never touches Supabase directly (only through [CoupleService]), so every
/// path, including a successful or rejected join, is testable with a fake.
class PairingService {
  PairingService({
    required CoupleService coupleService,
    required KeyManagementService keyManagementService,
    required Future<void> Function() notifyPartnerPaired,
  }) : _coupleService = coupleService,
       _keys = keyManagementService,
       _notifyPartnerPaired = notifyPartnerPaired;

  final CoupleService _coupleService;
  final KeyManagementService _keys;
  final Future<void> Function() _notifyPartnerPaired;

  /// Creates a workspace and mints the couple's photo key on this device.
  ///
  /// The key is stored only after the workspace exists, tagged with the
  /// couple id it belongs to (see
  /// KeyManagementService.purgeCoupleKeyIfForDifferentCouple): storing it
  /// before the RPC tagged it with whatever couple id the session held --
  /// none on a first pairing, the previous relationship's on a re-pair.
  ///
  /// [keyOwnerId] keys this device's keypair; see KeyManagementService's
  /// class doc for why two accounts must never share one.
  Future<CreatedWorkspace> createWorkspace({required String keyOwnerId}) async {
    final publicKey = await _keys.getOrCreatePublicKeyBase64(keyOwnerId);
    final coupleKeyBytes = await _keys.generateCoupleKey();
    final secret = RecoverySecret.generate();

    final result = await _coupleService.createRelationshipWorkspace(
      publicKey: publicKey,
      recoveryVerifier: await RecoverySecret.verifierOf(secret),
    );
    final coupleId = result['couple_id'] as String;
    await _keys.storeCoupleKey(keyOwnerId, coupleKeyBytes, coupleId: coupleId);
    final recoveryCode = _recoveryCodeFrom(result, secret);
    await _backUpKey(coupleKeyBytes, recoveryCode, coupleId);

    return CreatedWorkspace(
      coupleId: coupleId,
      pairingCode: result['pairing_code'] as String,
      recoveryCode: recoveryCode,
    );
  }

  /// The current 20-minute pairing code, rotated when [forceRotate] or
  /// expired. Null when the server returned none or the call failed: the
  /// caller keeps the code it has.
  Future<String?> refreshPairingCode({bool forceRotate = false}) async {
    try {
      final result = await _coupleService.getOrRotatePairingCode(
        forceRotate: forceRotate,
      );
      if (result['success'] != true) return null;
      final code = result['pairing_code'] as String?;
      return (code == null || code.isEmpty) ? null : code;
    } catch (e) {
      debugPrint('PairingService: refreshing the pairing code failed: $e');
      return null;
    }
  }

  /// Joins the couple [code] belongs to as [userId].
  ///
  /// Posts this device's public key so the creator can wrap the couple
  /// photo key for it (CoupleKeyExchange.wrapForPartnerIfHeld, once their
  /// couples stream sees this partner). Throws an [Exception] whose message
  /// is the user-facing reason ([pairingFailureMessage]) when the server
  /// refuses. Telling the partner is best-effort; reading the couple's
  /// details happens after it, as it always has.
  Future<JoinedCouple> join(String code, {required String userId}) async {
    final publicKey = await _keys.getOrCreatePublicKeyBase64(userId);
    final result = await _coupleService.joinWithCode(
      code,
      publicKey: publicKey,
    );
    if (result['success'] as bool? ?? false) {
      try {
        await _notifyPartnerPaired();
      } catch (e) {
        debugPrint('PairingService: pairing partner notification failed: $e');
      }
      final coupleId = result['couple_id'] as String;
      return JoinedCouple(
        coupleId: coupleId,
        partnerId: result['partner_id'] as String,
        couple: await _coupleService.fetchCouple(coupleId),
      );
    }
    debugPrint('join_relationship_with_code failed: ${result['error_code']}');
    throw Exception(pairingFailureMessage(result));
  }

  /// Reconnects to a couple with its recovery code. Returns the couple id,
  /// or null when the code was not accepted. Throws an [Exception] with a
  /// user-facing message when recovery is locked after too many attempts.
  ///
  /// A recovering device lost whatever keypair it had (that is the premise
  /// of recovery), so it posts a fresh public key; the surviving partner
  /// re-wraps the couple photo key for it.
  Future<String?> recover(
    String code, {
    required String keyOwnerId,
    DateTime? now,
  }) async {
    final publicKey = await _keys.getOrCreatePublicKeyBase64(keyOwnerId);
    final result = await _recoverWith(code, publicKey);
    if (result['success'] as bool? ?? false) {
      final coupleId = result['couple_id'] as String;
      // This device has just made a fresh keypair, so it holds no photo key.
      // The backup opens with the code just entered; without one, the
      // partner's device re-wraps the key for this one as before.
      final restored = await restoreKey(
        code,
        keyOwnerId: keyOwnerId,
        coupleId: coupleId,
      );
      debugPrint('PairingService: photo key after recovery: ${restored.name}');
      return coupleId;
    }
    final errorCode = result['error_code'] as String?;
    if (errorCode == 'USER_LOCKED' || errorCode == 'COUPLE_LOCKED') {
      final minutes = _minutesUntil(result['retry_after'], now);
      throw Exception(
        'Too many recovery attempts. Please try again in $minutes minute${minutes == 1 ? '' : 's'}.',
      );
    }
    return null;
  }

  /// Sends the lookup half and the secret's verifier, so the secret stays on
  /// this device. A code made before verifiers existed can only be checked
  /// whole: the server says so (FULL_CODE_REQUIRED, not counted as a failed
  /// attempt), and only then is the full code sent. The server generated
  /// those codes, so it already knew them. Anything not shaped like a
  /// recovery code is sent as typed, for the server to refuse.
  Future<Map<String, dynamic>> _recoverWith(
    String code,
    String publicKey,
  ) async {
    final lookupKey = CoupleKeyBackup.lookupKeyOf(code);
    final secret = CoupleKeyBackup.secretOf(code);
    if (lookupKey != null && secret != null) {
      final result = await _coupleService.recoverWithCode(
        lookupKey,
        publicKey: publicKey,
        recoveryVerifier: await RecoverySecret.verifierOf(secret),
      );
      if (result['error_code'] != 'FULL_CODE_REQUIRED') return result;
    }
    return _coupleService.recoverWithCode(code, publicKey: publicKey);
  }

  /// The recovery code to show: assembled from the server's lookup half and
  /// this device's [secret], or -- from a server that predates verifiers --
  /// the code it generated itself.
  static String _recoveryCodeFrom(Map<String, dynamic> result, String secret) {
    final lookupKey = result['recovery_lookup_key'] as String?;
    if (lookupKey != null) return RecoverySecret.format(lookupKey, secret);
    return result['recovery_code'] as String;
  }

  /// Rotates the recovery code server-side and returns the new plaintext.
  ///
  /// The server drops the photo key's backup with the old code. When this
  /// device holds the key for [coupleId], it backs it up again under the
  /// new one.
  Future<String> regenerateRecoveryCode({
    String? keyOwnerId,
    String? coupleId,
  }) async {
    final secret = RecoverySecret.generate();
    final result = await _coupleService.regenerateRecoveryCode(
      recoveryVerifier: await RecoverySecret.verifierOf(secret),
    );
    final code = _recoveryCodeFrom(result, secret);
    if (keyOwnerId != null && coupleId != null) {
      final key = await _keys.loadCoupleKey(keyOwnerId);
      if (key != null) await _backUpKey(key, code, coupleId);
    }
    return code;
  }

  /// Unlocks the couple photo key on this device from its backup, using the
  /// recovery code the user entered (audit F-05).
  ///
  /// Never replaces a key the device already holds: a backup can be older
  /// than that key, and swapping keys would hide every photo shared since.
  Future<PhotoKeyRestore> restoreKey(
    String recoveryCode, {
    required String keyOwnerId,
    required String coupleId,
  }) async {
    if (await _keys.loadCoupleKey(keyOwnerId) != null) {
      return PhotoKeyRestore.alreadyHeld;
    }
    final String? backup;
    try {
      backup = await _coupleService.fetchCoupleKeyBackup();
    } catch (e) {
      debugPrint('PairingService: fetching the photo key backup failed: $e');
      return PhotoKeyRestore.unavailable;
    }
    if (backup == null) return PhotoKeyRestore.noBackup;

    final key = await CoupleKeyBackup.open(
      backup: backup,
      recoveryCode: recoveryCode,
      coupleId: coupleId,
    );
    if (key == null) return PhotoKeyRestore.wrongCode;
    await _keys.storeCoupleKey(keyOwnerId, key, coupleId: coupleId);
    return PhotoKeyRestore.restored;
  }

  /// Whether the couple has a photo key backup for its current recovery
  /// code. Null when that can't be checked (offline).
  Future<bool?> hasKeyBackup() async {
    try {
      return await _coupleService.fetchCoupleKeyBackup() != null;
    } catch (e) {
      debugPrint('PairingService: checking the photo key backup failed: $e');
      return null;
    }
  }

  /// Seals [coupleKey] under [recoveryCode] and stores it. Best-effort: a
  /// failure leaves the couple without a backup, which they can make again
  /// by getting a new recovery code, so it is logged rather than thrown.
  Future<void> _backUpKey(
    Uint8List coupleKey,
    String recoveryCode,
    String coupleId,
  ) async {
    final lookupKey = CoupleKeyBackup.lookupKeyOf(recoveryCode);
    if (lookupKey == null) {
      debugPrint(
        'PairingService: not a recovery code; photo key not backed up',
      );
      return;
    }
    try {
      final sealed = await CoupleKeyBackup.seal(
        coupleKey: coupleKey,
        recoveryCode: recoveryCode,
        coupleId: coupleId,
      );
      final stored = await _coupleService.storeCoupleKeyBackup(
        lookupKey,
        sealed,
      );
      if (!stored) {
        debugPrint('PairingService: the server refused the photo key backup');
      }
    } catch (e) {
      debugPrint('PairingService: backing up the photo key failed: $e');
    }
  }
}

/// What [PairingService.restoreKey] did.
enum PhotoKeyRestore {
  /// The key is now on this device.
  restored,

  /// This device already had a key; nothing changed.
  alreadyHeld,

  /// The couple has no backup for its current recovery code.
  noBackup,

  /// The code doesn't open the backup.
  wrongCode,

  /// The backup couldn't be fetched (offline).
  unavailable,
}

/// What [PairingService.createWorkspace] made.
@immutable
class CreatedWorkspace {
  const CreatedWorkspace({
    required this.coupleId,
    required this.pairingCode,
    required this.recoveryCode,
  });

  final String coupleId;
  final String pairingCode;
  final String recoveryCode;
}

/// The couple [PairingService.join] joined. [couple] is its `couples` row,
/// or null if it could not be read.
@immutable
class JoinedCouple {
  const JoinedCouple({
    required this.coupleId,
    required this.partnerId,
    required this.couple,
  });

  final String coupleId;
  final String partnerId;
  final Map<String, dynamic>? couple;
}

/// Whether [code] (already trimmed and upper-cased) is worth sending to
/// `join_relationship_with_code`. Codes are 8 characters since
/// 20261003000200_harden_pairing.sql; a 6-character code issued before that
/// stays valid until it expires (at most 20 minutes), so both are accepted.
/// The server re-validates -- this only spares an obviously malformed round
/// trip.
bool isPlausiblePairingCode(String code) =>
    RegExp(r'^[A-Z0-9]{6,8}$').hasMatch(code);

/// Maps a failed `join_relationship_with_code` result to the message shown to
/// the user, keyed on the RPC's stable `error_code` -- never on Postgres
/// exception text.
String pairingFailureMessage(Map<String, dynamic> result, {DateTime? now}) {
  switch (result['error_code']) {
    case 'INVALID_CODE':
      return 'Hmm, we couldn\'t find that connection code. Please check it with your partner.';
    case 'CODE_EXPIRED':
      return 'That code has expired. Ask your partner for their new code.';
    case 'ALREADY_PAIRED':
      return 'You\'re already connected to a partner.';
    case 'INVALID_SESSION':
      return 'Your session has expired. Please sign in again.';
    case 'RATE_LIMITED':
      final minutes = _minutesUntil(result['retry_after'], now);
      return 'Too many attempts. Please try again in $minutes minute${minutes == 1 ? '' : 's'}.';
    default:
      return 'Pairing failed. Please try again.';
  }
}

/// Whole minutes until [retryAfter] (an ISO timestamp from the server),
/// between 1 and 15; 15 when it is missing or unreadable.
int _minutesUntil(Object? retryAfter, DateTime? now) {
  final at = DateTime.tryParse(retryAfter as String? ?? '');
  if (at == null) return 15;
  return (at.difference(now ?? DateTime.now()).inSeconds / 60).ceil().clamp(
    1,
    15,
  );
}
