import 'package:days_together/core/network/profile_service.dart';

/// A substitute for [ProfileService] (private constructor, so implemented
/// rather than extended -- see fake_couple_service.dart). Records every
/// write; a test sets [error] to make the writes fail.
class FakeProfileService implements ProfileService {
  final List<(String, Map<String, dynamic>)> userUpdates = [];
  final List<(String, Map<String, dynamic>)> partnerUpdates = [];
  final List<String> uploadedPaths = [];
  Object? error;

  @override
  Future<void> updateUserDetails(
    String userId,
    Map<String, dynamic> data,
  ) async {
    if (error != null) throw error!;
    userUpdates.add((userId, data));
  }

  @override
  Future<void> updatePartnerProfile(
    String targetUserId,
    Map<String, dynamic> updates,
  ) async {
    if (error != null) throw error!;
    partnerUpdates.add((targetUserId, updates));
  }

  @override
  Future<String> uploadAvatar({
    required String bucketName,
    required String filePath,
    required String storagePath,
  }) async {
    if (error != null) throw error!;
    uploadedPaths.add(storagePath);
    return storagePath;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not faked');
}
