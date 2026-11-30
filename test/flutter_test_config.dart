// Applies to every test under test/ (flutter_test's global config hook).
//
// Gives tests a real SQLite: RecentActivityService used to fail its database
// open in every test run ("databaseFactory not initialized"), which both
// spammed the output and left its real behaviour -- including the
// clearAll() SessionDataWiper relies on -- untestable. Each test file runs in
// its own isolate, and the database is in-memory, so nothing persists
// between files or touches the disk.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:days_together/app/theme/app_typography.dart';

import 'package:days_together/core/activity/recent_activity_service.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  RecentActivityService.databasePathOverride = inMemoryDatabasePath;
  await _preloadBundledFonts();
  await testMain();
}

/// The app's faces are bundled under assets/fonts and loaded by
/// google_fonts on first use. Loaded lazily, each one finishes mid-test and
/// fires a "system fonts changed" relayout after the test has ended ("an
/// animation is still running after the widget tree was disposed"). Loading
/// every role once here, before any test, keeps tests deterministic and
/// proves the bundle is complete: runtime fetching is off, so a missing
/// weight fails loudly instead of reaching for the network.
Future<void> _preloadBundledFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final weight in const [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
  ]) {
    AppTypography.body(fontWeight: weight);
    AppTypography.captionMono(fontWeight: weight);
    AppTypography.heading(fontWeight: weight);
  }
  AppTypography.lora(fontStyle: FontStyle.italic);
  AppTypography.lora(fontStyle: FontStyle.italic, fontWeight: FontWeight.w500);
  GoogleFonts.instrumentSans(fontWeight: FontWeight.w700);
  GoogleFonts.instrumentSans(fontStyle: FontStyle.italic);
  try {
    await GoogleFonts.pendingFonts();
  } catch (_) {
    // A face the bundle lacks surfaces in the test that uses it.
  }
}
