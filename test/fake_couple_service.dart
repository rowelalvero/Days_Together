import 'package:days_together/core/network/couple_service.dart';

/// A controllable substitute for [CoupleService], injected into
/// [CoupleSession]'s constructor (ADR-010's exception: "singletons convert
/// to providers only when a specific test needs a fake"). Implements the
/// interface directly rather than extending [CoupleService], since that
/// class's constructor is private (`CoupleService._()`) and cannot be
/// invoked from outside its own library.
///
/// Each method either returns [response] (or the value configured via the
/// per-method fields below when set) or throws [errorToThrow] when set, so a
/// test can script both the success and failure branch of whatever call it
/// is exercising without touching Supabase.
class FakeCoupleService implements CoupleService {
  Map<String, dynamic>? createWorkspaceResponse;
  Object? createWorkspaceError;
  int createWorkspaceCallCount = 0;

  Map<String, dynamic>? joinWithCodeResponse;
  Object? joinWithCodeError;
  int joinWithCodeCallCount = 0;
  String? lastJoinCode;

  Map<String, dynamic>? getOrRotatePairingCodeResponse;
  Map<String, dynamic>? recoverWithCodeResponse;
  Map<String, dynamic>? regenerateRecoveryCodeResponse;

  String? lastCreateWorkspacePublicKey;
  String? lastJoinPublicKey;
  String? lastRecoverPublicKey;

  /// The recovery verifiers each call sent.
  String? lastCreateVerifier;
  String? lastRegenerateVerifier;
  final List<({String code, String? verifier})> recoverCalls = [];

  /// Responses for successive recover calls; [recoverWithCodeResponse] after.
  final List<Map<String, dynamic>> recoverResponses = [];

  @override
  Future<Map<String, dynamic>> createRelationshipWorkspace({
    String? publicKey,
    String? recoveryVerifier,
  }) async {
    lastCreateVerifier = recoveryVerifier;
    createWorkspaceCallCount++;
    lastCreateWorkspacePublicKey = publicKey;
    if (createWorkspaceError != null) throw createWorkspaceError!;
    return createWorkspaceResponse ??
        {
          'couple_id': 'fake-couple-id',
          'pairing_code': 'FAKE01',
          'recovery_code': 'FAKE-RECOVERY',
        };
  }

  @override
  Future<Map<String, dynamic>> getOrRotatePairingCode({
    bool forceRotate = false,
  }) async {
    return getOrRotatePairingCodeResponse ??
        {'success': true, 'pairing_code': 'FAKE01'};
  }

  @override
  Future<Map<String, dynamic>> joinWithCode(
    String code, {
    String? publicKey,
  }) async {
    joinWithCodeCallCount++;
    lastJoinCode = code;
    lastJoinPublicKey = publicKey;
    if (joinWithCodeError != null) throw joinWithCodeError!;
    return joinWithCodeResponse ??
        {'success': false, 'error': 'not configured'};
  }

  @override
  Future<Map<String, dynamic>> recoverWithCode(
    String code, {
    String? publicKey,
    String? recoveryVerifier,
  }) async {
    lastRecoverPublicKey = publicKey;
    recoverCalls.add((code: code, verifier: recoveryVerifier));
    if (recoverResponses.isNotEmpty) return recoverResponses.removeAt(0);
    return recoverWithCodeResponse ??
        {'success': false, 'error': 'not configured'};
  }

  @override
  Future<Map<String, dynamic>> regenerateRecoveryCode({
    String? recoveryVerifier,
  }) async {
    lastRegenerateVerifier = recoveryVerifier;
    return regenerateRecoveryCodeResponse ??
        {'success': false, 'error': 'not configured'};
  }

  /// The `couples` row [fetchCouple] returns for any id.
  Map<String, dynamic>? coupleRow;

  @override
  Future<Map<String, dynamic>?> fetchCouple(String coupleId) async => coupleRow;

  /// Every [updateCouple] call, in order.
  final List<(String, Map<String, dynamic>)> coupleUpdates = [];
  Object? updateCoupleError;

  @override
  Future<void> updateCouple(String coupleId, Map<String, dynamic> data) async {
    if (updateCoupleError != null) throw updateCoupleError!;
    coupleUpdates.add((coupleId, data));
  }

  /// The stored key backup and the lookup key it was stored for. A test
  /// sets [currentLookupKey] to make a store for any other code fail.
  String? keyBackup;
  String? keyBackupLookupKey;
  String? currentLookupKey;
  Object? keyBackupError;

  @override
  Future<bool> storeCoupleKeyBackup(String lookupKey, String backup) async {
    if (keyBackupError != null) throw keyBackupError!;
    if (currentLookupKey != null && lookupKey != currentLookupKey) {
      return false;
    }
    keyBackup = backup;
    keyBackupLookupKey = lookupKey;
    return true;
  }

  @override
  Future<String?> fetchCoupleKeyBackup() async {
    if (keyBackupError != null) throw keyBackupError!;
    return keyBackup;
  }

  @override
  Future<void> disconnectRelationshipWorkspace() async {}
}
