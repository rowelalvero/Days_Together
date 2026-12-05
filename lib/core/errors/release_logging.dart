import 'package:flutter/foundation.dart';

/// Makes `debugPrint` silent in release builds (audit F-17).
///
/// Flutter does not strip `debugPrint` from release builds: every line goes
/// to the device log (logcat), which other tools on the device and anyone
/// with a USB cable can read, and the app's log lines can include server
/// error messages. Debug and profile builds keep logging as before.
///
/// Errors are not lost: an unexpected failure is reported to Crashlytics,
/// scrubbed, through `CrashReporter` (see "Crash reporting" in CLAUDE.md).
/// Log lines are deliberately not forwarded there as breadcrumbs, so what
/// a report carries stays limited to the error itself.
///
/// Call once, first thing in `main()`. Logging goes through `debugPrint`
/// only: `test/release_logging_test.dart` fails on a bare print call or a
/// `dart:developer` import in `lib/`.
void silenceDebugPrintInRelease({bool isRelease = kReleaseMode}) {
  if (!isRelease) return;
  debugPrint = (String? message, {int? wrapWidth}) {};
}
