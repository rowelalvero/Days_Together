// Memories hold up to three photos (TimelineItemData.photoUrls, cover
// first). Pins the model's reading of old single-photo memories and the two
// shared widgets the add/edit forms and the timeline use.

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/shared/models/app_settings.dart';
import 'package:days_together/shared/models/timeline_model.dart';
import 'package:days_together/shared/widgets/attachment_upload.dart';
import 'package:days_together/shared/widgets/photo_folder.dart';
import 'package:flutter_test/flutter_test.dart';

TimelineItemData _memory({
  String? imagePath,
  String? networkImageUrl,
  List<String> photoUrls = const [],
}) => TimelineItemData(
  title: 'Pier',
  description: '',
  date: DateTime(2026, 11, 30),
  isImageCard: true,
  position: 0,
  imagePath: imagePath,
  networkImageUrl: networkImageUrl,
  photoUrls: photoUrls,
);

void main() {
  final theme = ThemeManager.getTheme(ThemeType.offWhite);

  group('TimelineItemData.photoRefs', () {
    test('a multi-photo memory lists its photos, cover first', () {
      final m = _memory(
        imagePath: '/data/a.jpg',
        networkImageUrl: 'couples/c/timeline/x_1_0.jpg',
        photoUrls: const [
          'couples/c/timeline/x_1_0.jpg',
          'couples/c/timeline/x_1_1.jpg',
          '/data/c.jpg',
        ],
      );
      expect(m.photoRefs, hasLength(3));
      expect(m.photoRefs.first, 'couples/c/timeline/x_1_0.jpg');
    });

    test('a memory from before multi-photo reads as its single photo', () {
      expect(_memory(networkImageUrl: 'couples/c/timeline/x.jpg').photoRefs, [
        'couples/c/timeline/x.jpg',
      ]);
      expect(_memory(imagePath: '/data/a.jpg').photoRefs, ['/data/a.jpg']);
      // Both set: the synced Storage copy is the photo; the local file is
      // only the device's cache of it.
      expect(
        _memory(
          imagePath: '/data/a.jpg',
          networkImageUrl: 'couples/c/timeline/x.jpg',
        ).photoRefs,
        ['couples/c/timeline/x.jpg'],
      );
      expect(_memory().photoRefs, isEmpty);
    });

    test('local files and Storage paths are told apart', () {
      expect(TimelineItemData.isLocalRef('/data/user/0/app/a.jpg'), isTrue);
      expect(TimelineItemData.isLocalRef(r'C:\photos\a.jpg'), isTrue);
      expect(TimelineItemData.isLocalRef('couples/c/timeline/x.jpg'), isFalse);
      expect(TimelineItemData.maxPhotos, 3);
    });
  });

  group('AttachmentUpload', () {
    Future<List<String>> pump(
      WidgetTester tester,
      List<String> items, {
      bool enabled = true,
    }) async {
      final calls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: AttachmentUpload(
                items: items,
                max: 3,
                theme: theme,
                enabled: enabled,
                onAdd: () => calls.add('add'),
                onRemove: (i) => calls.add('remove $i'),
                thumbnailBuilder: (context, item, i) => Text('thumb $item'),
              ),
            ),
          ),
        ),
      );
      return calls;
    }

    testWidgets('offers an add slot while there is room', (tester) async {
      final calls = await pump(tester, ['a']);
      expect(find.text('thumb a'), findsOneWidget);
      expect(find.text('Cover'), findsOneWidget);
      expect(find.text('1 of 3 photos'), findsOneWidget);
      await tester.tap(find.text('Add photo'));
      await tester.tap(find.byTooltip('Remove photo 1'));
      expect(calls, ['add', 'remove 0']);
    });

    testWidgets('has no add slot once full', (tester) async {
      await pump(tester, ['a', 'b', 'c']);
      expect(find.text('thumb c'), findsOneWidget);
      expect(find.text('Add photo'), findsNothing);
      expect(
        find.text('3 of 3 photos · the first is the cover'),
        findsOneWidget,
      );
    });

    testWidgets('does nothing while disabled (saving)', (tester) async {
      final calls = await pump(tester, ['a'], enabled: false);
      await tester.tap(find.text('Add photo'));
      await tester.tap(find.byTooltip('Remove photo 1'));
      expect(calls, isEmpty);
      expect(find.text('thumb a'), findsOneWidget);
    });
  });

  group('PhotoFolder', () {
    Future<void> pump(WidgetTester tester, int count) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: PhotoFolder(
              count: count,
              photoBuilder: (context, i) => Text('photo $i'),
            ),
          ),
        ),
      ),
    );

    testWidgets('fans every photo with a count badge', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, 3);
      expect(find.text('photo 0'), findsOneWidget);
      expect(find.text('photo 2'), findsOneWidget);
      expect(find.text('3 photos'), findsOneWidget);
      expect(find.bySemanticsLabel('3 photos'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a single photo has no badge', (tester) async {
      await pump(tester, 1);
      expect(find.text('photo 0'), findsOneWidget);
      expect(find.textContaining('photos'), findsNothing);
    });
  });
}
