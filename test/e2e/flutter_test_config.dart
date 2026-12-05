// Overrides test/flutter_test_config.dart for test/e2e/ (Flutter uses the
// nearest config file).
//
// The parent config initializes TestWidgetsFlutterBinding to preload fonts
// and installs mocks for widget tests. That binding replaces dart:io's
// HttpClient with one that answers every request with an empty 400, so the
// e2e tests -- which talk to a real local Supabase over HTTP and WebSocket --
// could never sign in ("AuthUnknownException: Received an empty response
// with status code 400"). They need none of that setup.

import 'dart:async';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await testMain();
}
