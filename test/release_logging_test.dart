// Release builds write nothing to the device log (audit F-17).

import 'dart:io';

import 'package:days_together/core/errors/release_logging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DebugPrintCallback original;
  final printed = <String?>[];

  setUp(() {
    original = debugPrint;
    printed.clear();
    debugPrint = (String? message, {int? wrapWidth}) => printed.add(message);
  });
  tearDown(() => debugPrint = original);

  test('a release build prints nothing', () {
    silenceDebugPrintInRelease(isRelease: true);
    debugPrint('server said: invalid token for a@b.co');
    expect(printed, isEmpty);
  });

  test('debug and profile builds still log', () {
    silenceDebugPrintInRelease(isRelease: false);
    debugPrint('still here');
    expect(printed, ['still here']);
  });

  test('main() silences logging before anything else runs', () {
    final src = File('lib/main.dart').readAsStringSync();
    final body = src.substring(src.indexOf('void main() {'));
    final firstCall = RegExp(r'^\s+(\w+)\(', multiLine: true).firstMatch(body);
    expect(firstCall?.group(1), 'silenceDebugPrintInRelease');
  });

  test('lib/ logs only through debugPrint', () {
    final offenders = <String>[];
    var scanned = 0;
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      scanned++;
      final src = f.readAsStringSync();
      if (RegExp(r'(^|[^\w.])print\(', multiLine: true).hasMatch(src) ||
          src.contains("import 'dart:developer'")) {
        offenders.add(f.path);
      }
    }
    expect(scanned, greaterThan(300)); // the sources were actually read
    expect(offenders, isEmpty);
  });
}
