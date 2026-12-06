import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:days_together/core/constants/tables.dart';

/// A service to encapsulate all relationship pairing, unlinking, and recovery transactions.
class CoupleService {
  CoupleService._();

  /// The singleton instance of the CoupleService.
  static final CoupleService instance = CoupleService._();

  /// Creates a new relationship workspace.
  /// Returns a map containing 'couple_id', 'pairing_code', and 'recovery_code'.
  ///
  /// [publicKey] is this device's base64 X25519 public key, posted for E2EE
  /// photo encryption's key exchange (see KeyManagementService). Optional so
  /// a not-yet-rebuilt client still works -- the RPC param defaults to NULL.
  ///
  /// [recoveryVerifier] is the verifier of a recovery secret this device
  /// made (see RecoverySecret). With it, the result carries only
  /// `recovery_lookup_key`, and the app assembles the code.
  Future<Map<String, dynamic>> createRelationshipWorkspace({
    String? publicKey,
    String? recoveryVerifier,
  }) async {
    final response = await Supabase.instance.client.rpc(
      'create_relationship_workspace',
      params: {
        'p_public_key': ?publicKey,
        'p_recovery_verifier': ?recoveryVerifier,
      },
    );
    return Map<String, dynamic>.from(response);
  }

  /// Fetches the active pairing code or rotates it if older than 20 minutes.
  Future<Map<String, dynamic>> getOrRotatePairingCode({
    bool forceRotate = false,
  }) async {
    final response = await Supabase.instance.client.rpc(
      'get_or_rotate_pairing_code',
      params: {'p_force_rotate': forceRotate},
    );
    return Map<String, dynamic>.from(response);
  }

  /// Attempts to join a workspace using an 8-character invitation code via
  /// Database RPC. Failures come back as `{success: false, error_code}` rather
  /// than an exception (see 20261003000200_harden_pairing.sql).
  ///
  /// [publicKey] -- see [createRelationshipWorkspace].
  Future<Map<String, dynamic>> joinWithCode(
    String code, {
    String? publicKey,
  }) async {
    final params = <String, dynamic>{'p_pairing_code': code};
    if (publicKey != null) params['p_public_key'] = publicKey;
    final response = await Supabase.instance.client.rpc(
      'join_relationship_with_code',
      params: params,
    );
    return Map<String, dynamic>.from(response);
  }

  /// Reconnects a user to a workspace using a recovery code.
  ///
  /// [publicKey] -- see [createRelationshipWorkspace].
  ///
  /// With [recoveryVerifier], [code] is only the lookup half, and the secret
  /// never leaves the device. An `error_code` of `FULL_CODE_REQUIRED` means
  /// the code predates verifiers and must be sent whole.
  Future<Map<String, dynamic>> recoverWithCode(
    String code, {
    String? publicKey,
    String? recoveryVerifier,
  }) async {
    final params = <String, dynamic>{
      'p_recovery_code': code,
      'p_public_key': ?publicKey,
      'p_recovery_verifier': ?recoveryVerifier,
    };
    final response = await Supabase.instance.client.rpc(
      'recover_relationship_with_code',
      params: params,
    );
    return Map<String, dynamic>.from(response);
  }

  /// Regenerates a new recovery code for the workspace.
  ///
  /// [recoveryVerifier] -- see [createRelationshipWorkspace].
  Future<Map<String, dynamic>> regenerateRecoveryCode({
    String? recoveryVerifier,
  }) async {
    final response = await Supabase.instance.client.rpc(
      'regenerate_recovery_code',
      params: {'p_recovery_verifier': ?recoveryVerifier},
    );
    return Map<String, dynamic>.from(response);
  }

  /// The couple's `couples` row, or null when it can't be read (RLS lets
  /// only its two partners see it).
  Future<Map<String, dynamic>?> fetchCouple(String coupleId) {
    return Supabase.instance.client
        .from(Tables.couples)
        .select()
        .eq('id', coupleId)
        .maybeSingle();
  }

  /// Updates columns of the couple's `couples` row (RLS lets only its two
  /// partners write it).
  Future<void> updateCouple(String coupleId, Map<String, dynamic> data) async {
    await Supabase.instance.client
        .from(Tables.couples)
        .update(data)
        .eq('id', coupleId);
  }

  /// Stores the couple photo key's backup, sealed under the recovery code
  /// whose public lookup half is [lookupKey]. False when the server refuses:
  /// the caller isn't a member, or that is no longer the couple's code.
  Future<bool> storeCoupleKeyBackup(String lookupKey, String backup) async {
    final response = await Supabase.instance.client.rpc(
      'store_couple_key_backup',
      params: {'p_lookup_key': lookupKey, 'p_backup': backup},
    );
    return response == true;
  }

  /// The couple photo key's backup for the current recovery code, or null
  /// when there is none.
  Future<String?> fetchCoupleKeyBackup() async {
    final response = await Supabase.instance.client.rpc(
      'get_couple_key_backup',
    );
    return response as String?;
  }

  /// Unlinks the current user, clearing workspace links in the database.
  Future<void> disconnectRelationshipWorkspace() async {
    await Supabase.instance.client.rpc('disconnect_relationship_workspace');
  }
}
