import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Crash reporting (audit F-12): uncaught errors, and the failures worth
/// knowing about, go to Firebase Crashlytics -- scrubbed first.
///
/// Days Together holds a couple's private life, so a report never carries
/// who it came from or what they wrote:
///   * no user identifier or custom keys are ever set;
///   * every message (the error's text, the reason, Flutter's context) goes
///     through [scrubReportText], which removes email addresses, tokens,
///     signed-URL parameters and ids;
///   * the error is reported as its type plus that scrubbed text, never the
///     original object, whose fields could hold message content.
/// Stack traces are kept: they name code, not people.
///
/// Debug builds report nothing. Until [init] succeeds (or where Firebase
/// isn't configured, as on iOS without GoogleService-Info.plist), reports
/// only go to the debug console.
class CrashReporter {
  CrashReporter._();

  static final CrashReporter instance = CrashReporter._();

  FirebaseCrashlytics? _crashlytics;

  /// Whether reports reach Crashlytics.
  bool get isActive => _crashlytics != null;

  /// Brings up Firebase and Crashlytics. Safe to call more than once; never
  /// throws.
  Future<void> init() async {
    if (_crashlytics != null) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      if (!kDebugMode) _crashlytics = crashlytics;
    } catch (e) {
      debugPrint('CrashReporter: crash reporting unavailable: $e');
    }
  }

  /// Reports an uncaught or unexpected error. [reason] says where it
  /// happened, in words with no user data in them.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    final crashlytics = _crashlytics;
    if (crashlytics == null) {
      debugPrint('CrashReporter (not sent): $reason: $error');
      return;
    }
    try {
      await crashlytics.recordError(
        ScrubbedError.from(error),
        stack,
        reason: reason == null ? null : scrubReportText(reason),
        fatal: fatal,
      );
    } catch (e) {
      debugPrint('CrashReporter: could not record an error: $e');
    }
  }

  /// Reports an error Flutter caught (build, layout, paint, gestures).
  Future<void> recordFlutterError(FlutterErrorDetails details) => recordError(
    details.exception,
    details.stack,
    reason: details.context?.toDescription() ?? details.library,
    fatal: false,
  );
}

/// An error as it is sent: its original type, and its text scrubbed.
@immutable
class ScrubbedError implements Exception {
  const ScrubbedError(this.type, this.message);

  factory ScrubbedError.from(Object error) {
    // A FormatException's text quotes the input it choked on -- possibly a
    // message someone wrote. Keep only what went wrong.
    final text = error is FormatException ? error.message : error.toString();
    final scrubbed = scrubReportText(text);
    return ScrubbedError(
      error.runtimeType.toString(),
      scrubbed.length <= maxMessageLength
          ? scrubbed
          : '${scrubbed.substring(0, maxMessageLength)}…',
    );
  }

  /// Longer messages are cut: past this, they are rarely about the code.
  static const int maxMessageLength = 500;

  final String type;
  final String message;

  @override
  String toString() => '$type: $message';
}

final _email = RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+');
final _jwt = RegExp(r'eyJ[\w-]+\.[\w-]+\.[\w-]+');
final _bearer = RegExp(r'(Bearer\s+)\S+', caseSensitive: false);
final _uuid = RegExp(
  r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
);
final _queryValue = RegExp(r'([?&][\w.-]+=)[^&\s#]+');
final _longToken = RegExp(r'\b[A-Za-z0-9_\-+=]{32,}\b');

/// Removes from [text] what could identify a person or open their data:
/// email addresses, JWTs and bearer tokens, every URL query value (signed
/// Storage URLs carry their token there), UUIDs (user, couple and item
/// ids) and any other long token-like string.
String scrubReportText(String text) => text
    .replaceAll(_email, '<email>')
    .replaceAll(_jwt, '<jwt>')
    .replaceAllMapped(_bearer, (m) => '${m[1]}<token>')
    .replaceAllMapped(_queryValue, (m) => '${m[1]}<redacted>')
    .replaceAll(_uuid, '<id>')
    .replaceAll(_longToken, '<token>');
