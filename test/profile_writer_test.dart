// ProfileWriter (audit F-16, step 2): the profile, avatar and couple-detail
// writes, out of CoupleSession. Every write here went straight to the
// Supabase singleton before, so none of it could be tested.

import 'dart:io';

import 'package:days_together/core/constants/prefs_keys.dart';
import 'package:days_together/core/notifications/partner_notice.dart';
import 'package:days_together/core/session/couple_session.dart';
import 'package:days_together/core/session/profile_writer.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_couple_service.dart';
import 'fake_profile_service.dart';

/// [rows] as plain lists, which `expect` compares deeply (records don't).
List<List<Object?>> rows(List<(String, Map<String, dynamic>)> writes) => [
  for (final (id, data) in writes) [id, data],
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeProfileService profiles;
  late FakeCoupleService couples;
  late List<PartnerNotice> told;
  late ProfileWriter writer;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => '.',
        );
    profiles = FakeProfileService();
    couples = FakeCoupleService();
    told = [];
    writer = ProfileWriter(
      profileService: profiles,
      coupleService: couples,
      notifyPartner: (notice) async => told.add(notice),
    );
  });

  group('saves', () {
    test('write to the right row', () async {
      await writer.saveOwnDetails('me', {'display_name': 'Ana'});
      await writer.savePartnerDetails('them', {'display_name': 'Ben'});
      await writer.saveCoupleDetails('couple-1', {'story_title': 'Us'});

      expect(rows(profiles.userUpdates), [
        [
          'me',
          {'display_name': 'Ana'},
        ],
      ]);
      expect(rows(profiles.partnerUpdates), [
        [
          'them',
          {'display_name': 'Ben'},
        ],
      ]);
      expect(rows(couples.coupleUpdates), [
        [
          'couple-1',
          {'story_title': 'Us'},
        ],
      ]);
    });

    test('are best-effort: a failure is swallowed', () async {
      profiles.error = Exception('offline');
      couples.updateCoupleError = Exception('offline');

      await writer.saveOwnDetails('me', {'display_name': 'Ana'});
      await writer.savePartnerDetails('them', {'display_name': 'Ben'});
      await writer.saveCoupleDetails('couple-1', {'story_title': 'Us'});
      expect(profiles.userUpdates, isEmpty);
    });

    test('skip an empty write', () async {
      await writer.saveOwnDetails('me', {});
      await writer.saveCoupleDetails('couple-1', {});
      expect(profiles.userUpdates, isEmpty);
      expect(couples.coupleUpdates, isEmpty);
      await writer.saveOwnDetails('me', {'current_activity': null});
      expect(profiles.userUpdates, hasLength(1));
    });
  });

  test('coupleDetails names only the columns that are set', () {
    expect(ProfileWriter.coupleDetails(storyTitle: 'Us'), {
      'story_title': 'Us',
    });
    expect(ProfileWriter.coupleDetails(startDate: DateTime.utc(2024, 2, 14)), {
      'start_date': '2024-02-14T00:00:00.000Z',
    });
    expect(ProfileWriter.coupleDetails(startHour: 19, startMinute: 30), {
      'start_time_hour': 19,
      'start_time_minute': 30,
    });
    // An hour without a minute is not a time.
    expect(ProfileWriter.coupleDetails(startHour: 19), isEmpty);
  });

  group('uploadAvatar', () {
    test(
      'stores the picture under the couple, named by owner and time',
      () async {
        final dir = await Directory.systemTemp.createTemp('avatar');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/me.jpg')..writeAsBytesSync([1, 2, 3]);

        final ref = await writer.uploadAvatar(
          localPath: file.path,
          coupleId: 'couple-1',
          ownerId: 'me',
          missingFileMessage: 'gone',
          now: DateTime.fromMillisecondsSinceEpoch(1000),
        );

        expect(ref, 'couples/couple-1/avatars/me_1000.jpg');
        expect(profiles.uploadedPaths, [ref]);
      },
    );

    test(
      'a missing file throws the given message and uploads nothing',
      () async {
        await expectLater(
          writer.uploadAvatar(
            localPath: '${Directory.systemTemp.path}/no-such-avatar.jpg',
            coupleId: 'couple-1',
            ownerId: 'me',
            missingFileMessage: 'Selected avatar image file does not exist.',
          ),
          throwsA(predicate((e) => e.toString().contains('does not exist'))),
        );
        expect(profiles.uploadedPaths, isEmpty);
      },
    );
  });

  group('publishAvatars', () {
    test('records both refs, then tells the partner', () async {
      await writer.publishAvatars(
        userId: 'me',
        yourRef: 'couples/c/avatars/me_1.jpg',
        partnerId: 'them',
        partnerRef: 'couples/c/avatars/them_1.jpg',
      );
      await Future<void>.delayed(Duration.zero);

      expect(rows(profiles.userUpdates), [
        [
          'me',
          {'avatar_url': 'couples/c/avatars/me_1.jpg'},
        ],
      ]);
      expect(rows(profiles.partnerUpdates), [
        [
          'them',
          {'avatar_url': 'couples/c/avatars/them_1.jpg'},
        ],
      ]);
      expect(told, [PartnerNotice.profilePhotoUpdated]);
    });

    test('skips a side without a ref', () async {
      await writer.publishAvatars(
        userId: 'me',
        yourRef: 'couples/c/avatars/me_1.jpg',
        partnerId: 'them',
      );
      expect(profiles.userUpdates, hasLength(1));
      expect(profiles.partnerUpdates, isEmpty);
    });

    test('a failed write throws, so the screen can say so', () async {
      profiles.error = Exception('denied');
      await expectLater(
        writer.publishAvatars(userId: 'me', yourRef: 'r'),
        throwsException,
      );
    });

    test('a failed notification is only logged', () async {
      writer = ProfileWriter(
        profileService: profiles,
        coupleService: couples,
        notifyPartner: (_) async => throw Exception('push down'),
      );
      await writer.publishAvatars(userId: 'me', yourRef: 'r');
      await Future<void>.delayed(Duration.zero);
      expect(profiles.userUpdates, hasLength(1));
    });
  });

  test('CoupleSession saves story title, date and time locally even when '
      'the backend is unreachable', () async {
    final session = CoupleSession(
      coupleService: couples,
      profileService: profiles,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await session.setStoryTitle('Kyoto');
    await session.setStartTime(const TimeOfDay(hour: 19, minute: 30));

    expect(session.storyTitle, 'Kyoto');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefsKeys.storyTitle), 'Kyoto');
    expect(prefs.getInt(PrefsKeys.relationshipStartHour), 19);
    // Not in a couple yet: nothing is written to a couples row.
    expect(couples.coupleUpdates, isEmpty);
  });
}
