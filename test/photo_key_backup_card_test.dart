// PhotoKeyBackupCard (audit F-05): backup status on a phone with the photo
// key, and unlocking with the recovery code on a phone without it.

import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/shared/models/app_settings.dart' show ThemeType;
import 'package:days_together/core/session/pairing_service.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/relationship/presentation/profile/components/photo_key_backup_card.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/relationship/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSession extends SessionController {
  _FakeSession({required this.held, this.backedUp, this.result});

  bool held;
  final bool? backedUp;
  final PhotoKeyRestore? result;
  final List<String> triedCodes = [];

  @override
  SessionState build() => const SessionState();

  @override
  Future<({bool held, bool? backedUp})> loadPhotoKeyStatus() async =>
      (held: held, backedUp: backedUp);

  @override
  Future<PhotoKeyRestore> restorePhotoKey(String recoveryCode) async {
    triedCodes.add(recoveryCode);
    if (result == PhotoKeyRestore.restored) held = true;
    return result!;
  }
}

Future<void> _pump(WidgetTester tester, _FakeSession session) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionControllerProvider.overrideWith(() => session)],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PhotoKeyBackupCard(
              theme: ThemeManager.themes[ThemeType.midnightRose]!,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a phone with a backed-up key says so', (tester) async {
    await _pump(tester, _FakeSession(held: true, backedUp: true));
    expect(find.text('Photo backup'), findsOneWidget);
    expect(find.textContaining('your recovery code unlocks'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a phone without a backup is told how to make one', (
    tester,
  ) async {
    await _pump(tester, _FakeSession(held: true, backedUp: false));
    expect(find.text('Your photos aren\'t backed up'), findsOneWidget);
    expect(find.textContaining('Get a new recovery code'), findsOneWidget);
  });

  testWidgets('a phone without the key unlocks it with the recovery code', (
    tester,
  ) async {
    final session = _FakeSession(
      held: false,
      backedUp: true,
      result: PhotoKeyRestore.restored,
    );
    await _pump(tester, session);
    expect(find.text('Unlock your photos'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('photo-key-recovery-code')),
      'ABC123-K7M2-Q9XP-4HTR-W8ZN',
    );
    await tester.tap(find.text('Unlock photos'));
    await tester.pumpAndSettle();

    expect(session.triedCodes, ['ABC123-K7M2-Q9XP-4HTR-W8ZN']);
    expect(find.text('Photo backup'), findsOneWidget);
    expect(find.text('Unlock your photos'), findsNothing);
  });

  testWidgets('a wrong code says so and keeps the form', (tester) async {
    await _pump(
      tester,
      _FakeSession(held: false, result: PhotoKeyRestore.wrongCode),
    );
    await tester.enterText(
      find.byKey(const ValueKey('photo-key-recovery-code')),
      'ABC123-AAAA-BBBB-CCCC-DDDD',
    );
    await tester.tap(find.text('Unlock photos'));
    await tester.pumpAndSettle();

    expect(find.textContaining('doesn\'t unlock your photos'), findsOneWidget);
    expect(find.text('Unlock your photos'), findsOneWidget);
  });
}
