// Push notifications say what happened, never what anyone wrote (audit
// F-09): they show on the lock screen and pass through Google's push
// servers. sendPartnerNotification takes only a PartnerNotice, whose texts
// are constants, so user content can't reach one; these check the catalog
// itself.

import 'dart:io';

import 'package:days_together/core/notifications/notification_service.dart';
import 'package:days_together/core/notifications/partner_notice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every notice has a title and a body', () {
    expect(PartnerNotice.values, isNotEmpty);
    for (final n in PartnerNotice.values) {
      expect(n.title.trim(), isNotEmpty, reason: n.name);
      expect(n.body.trim(), isNotEmpty, reason: n.name);
    }
  });

  test('no notice quotes anything (a sign of embedded content)', () {
    for (final n in PartnerNotice.values) {
      expect(n.body, isNot(contains('"')), reason: n.name);
      expect(n.body, isNot(contains(':')), reason: n.name);
    }
  });

  test('tapping any notice opens a screen', () {
    final service = NotificationService();
    for (final n in PartnerNotice.values) {
      expect(
        service.targetForPayload({'feature': n.feature}),
        isNotNull,
        reason: '${n.name} (${n.feature}) routes nowhere',
      );
    }
  });

  test('nothing builds notification text outside the catalog', () {
    // The old shape: title/body strings at the call site.
    final offenders = <String>[];
    var calls = 0;
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      calls += 'sendPartnerNotification('.allMatches(src).length;
      if (RegExp(r'sendPartnerNotification\(\s*title:').hasMatch(src)) {
        offenders.add(f.path);
      }
    }
    expect(calls, greaterThan(20)); // the call sites were actually scanned
    expect(offenders, isEmpty);
  });

  test('the push function sends the same catalog (it picks the text)', () {
    final ts = File(
      'supabase/functions/send-push-notification/notices.ts',
    ).readAsStringSync();
    // Only the NOTICES block, not the fallbacks for older builds after it.
    final start = ts.indexOf('export const NOTICES');
    final catalog = ts.substring(start, ts.indexOf('\n};', start));
    final entry = RegExp(
      r'''^  (\w+): \{ feature: '([^']+)', title: '([^']+)', body: ('[^']*'|"[^"]*") \},$''',
      multiLine: true,
    );
    final server = {
      for (final m in entry.allMatches(catalog))
        m[1]!: (m[2]!, m[3]!, m[4]!.substring(1, m[4]!.length - 1)),
    };
    expect(
      server.keys,
      unorderedEquals(PartnerNotice.values.map((n) => n.name)),
    );
    for (final n in PartnerNotice.values) {
      expect(server[n.name], (n.feature, n.title, n.body), reason: n.name);
    }
  });
}
