import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:days_together/core/network/couple_service.dart';
import 'package:days_together/core/network/profile_service.dart';
import 'package:days_together/core/notifications/partner_notice.dart';
import 'package:days_together/core/storage/storage_url_service.dart';

/// Profile, avatar and couple-detail writes, out of [CoupleSession]
/// (audit F-16, step 2; [PairingService] was step 1).
///
/// Like [PairingService], it holds no state and reaches Supabase only
/// through [ProfileService] and [CoupleService]: the session decides what to
/// write and keeps its own fields and preferences, this class does the
/// writes. Saves are best-effort (logged, never thrown): the session has
/// already taken the new value locally, and `_syncLocalDetailsToCloud`
/// pushes it again on the next pairing. Avatar uploads and publishing do
/// throw, as they always have, so the screen can say the photo didn't save.
class ProfileWriter {
  ProfileWriter({
    required ProfileService profileService,
    required CoupleService coupleService,
    required Future<void> Function(PartnerNotice notice) notifyPartner,
  }) : _profiles = profileService,
       _couples = coupleService,
       _notifyPartner = notifyPartner;

  final ProfileService _profiles;
  final CoupleService _couples;
  final Future<void> Function(PartnerNotice notice) _notifyPartner;

  /// Writes [details] to this user's `users` row. Best-effort.
  Future<void> saveOwnDetails(
    String userId,
    Map<String, dynamic> details,
  ) async {
    if (details.isEmpty) return;
    try {
      await _profiles.updateUserDetails(userId, details);
    } catch (e) {
      debugPrint('ProfileWriter: saving own details failed: $e');
    }
  }

  /// Writes [details] to the partner's profile through
  /// `update_partner_profile`. Best-effort.
  Future<void> savePartnerDetails(
    String partnerId,
    Map<String, dynamic> details,
  ) async {
    if (details.isEmpty) return;
    try {
      await _profiles.updatePartnerProfile(partnerId, details);
    } catch (e) {
      debugPrint('ProfileWriter: saving partner details failed: $e');
    }
  }

  /// Writes [details] to the couple's `couples` row. Best-effort.
  Future<void> saveCoupleDetails(
    String coupleId,
    Map<String, dynamic> details,
  ) async {
    if (details.isEmpty) return;
    try {
      await _couples.updateCouple(coupleId, details);
    } catch (e) {
      debugPrint('ProfileWriter: saving couple details failed: $e');
    }
  }

  /// The `couples` columns for whichever of these are set.
  static Map<String, dynamic> coupleDetails({
    String? storyTitle,
    DateTime? startDate,
    int? startHour,
    int? startMinute,
  }) => {
    'story_title': ?storyTitle,
    if (startDate != null) 'start_date': startDate.toIso8601String(),
    if (startHour != null && startMinute != null) ...{
      'start_time_hour': startHour,
      'start_time_minute': startMinute,
    },
  };

  /// Uploads the avatar at [localPath] (end-to-end encrypted, see
  /// [ProfileService.uploadAvatar]) and returns its storage path.
  ///
  /// The path embeds a timestamp, so a new avatar is a new cache key and
  /// needs no cache busting. Throws [missingFileMessage] when the picked
  /// file is gone.
  Future<String> uploadAvatar({
    required String localPath,
    required String coupleId,
    required String ownerId,
    required String missingFileMessage,
    DateTime? now,
  }) async {
    if (!await File(localPath).exists()) {
      throw Exception(missingFileMessage);
    }
    final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return _profiles.uploadAvatar(
      bucketName: StorageBuckets.avatars,
      filePath: localPath,
      storagePath: 'couples/$coupleId/avatars/${ownerId}_$timestamp.jpg',
    );
  }

  /// Records new avatar refs on the profiles, then tells the partner.
  ///
  /// Each side is written only when both its user id and ref are known. A
  /// failed write throws, so the caller can report it. The notification
  /// does not hold up the caller, and its failure is only logged.
  Future<void> publishAvatars({
    String? userId,
    String? yourRef,
    String? partnerId,
    String? partnerRef,
  }) async {
    if (userId != null && yourRef != null) {
      await _profiles.updateUserDetails(userId, {'avatar_url': yourRef});
    }
    if (partnerId != null && partnerRef != null) {
      await _profiles.updatePartnerProfile(partnerId, {
        'avatar_url': partnerRef,
      });
    }
    unawaited(
      _notifyPartner(PartnerNotice.profilePhotoUpdated).catchError((Object e) {
        debugPrint('ProfileWriter: profile-photo notification failed: $e');
      }),
    );
  }
}
