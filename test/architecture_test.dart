// Architecture rules, enforced. See docs/architecture/architecture-rules.md
// and docs/architecture/testing-strategy.md for the full rationale.
//
// This suite is a ratchet: rules are added here only once they are actually
// true, as each migration phase makes them so (docs/architecture/
// migration-roadmap.md). It intentionally does NOT check every rule in
// architecture-rules.md yet -- only the two confirmed true as of Phase 0:
//
//   Rule 1 -- UI must not directly access Supabase.
//   Rule 13 (partial) -- no CustomPainter (a Flutter rendering type) lives
//     in lib/models/, since a model importing Flutter's rendering layer is
//     a model->UI layering violation.
//
//   Phase 1 exit criterion -- no lib/providers/ file other than
//     relationship_provider.dart itself references RelationshipProvider;
//     every domain provider depends on CoupleSession instead.
//   Phase 3 exit criteria -- lib/navigator_key.dart is deleted;
//     notification_service.dart imports no screen; MaterialPageRoute is
//     confined to the three files whose Navigator.push sites are dialogs,
//     not navigational destinations, and so are deliberately out of
//     go_router's scope (ADR-007).
//   Phase 4 exit criterion -- every class under lib/models/ has all-`final`
//     fields (ADR-003's "Neutral" consequence; the model-immutability rule
//     folded into Migration Phase 4).
//
// Plain dart:io file-walking and string search -- no new dependency, no
// codegen, consistent with this project's explicit no-over-engineering
// stance (docs/architecture/Days_Together_Architecture_Design_Specification.md
// section 6.3).

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

List<File> _dartFilesUnder(String relativeDir) {
  final dir = Directory(relativeDir);
  if (!dir.existsSync()) return [];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

/// Every model file, wherever it now lives. The feature-first migration
/// dissolved the flat `lib/models/` directory: single-feature entities moved
/// to `lib/features/<f>/domain/entities/` and the genuinely cross-feature
/// contracts to `lib/shared/models/`. Collecting them here keeps Rules 13 and
/// Phase 4 scanning the same set, and picks up a model added under a new
/// feature without a test edit.
List<File> _modelFiles() => [
  ..._dartFilesUnder('lib/shared/models'),
  ...Directory('lib/features').listSync().whereType<Directory>().expand(
    (d) => _dartFilesUnder('${d.path}/domain/entities'),
  ),
];

void main() {
  group('Architecture Rule 1 -- UI must not directly access Supabase', () {
    test('no file under lib/app/ imports supabase_flutter', () {
      final violations = <String>[];
      for (final file in _dartFilesUnder('lib/app')) {
        final content = file.readAsStringSync();
        if (content.contains("import 'package:supabase_flutter")) {
          violations.add(file.path);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Screens importing supabase_flutter directly (see ADR-004): $violations',
      );
    });

    test(
      'no widget file under lib/shared/ or lib/features/*/presentation/ imports supabase_flutter',
      () {
        // Phase 7b relocated lib/widgets/ into lib/shared/ (design-system-tier,
        // feature-agnostic components) and lib/features/<name>/presentation/
        // (feature-specific ones) -- this is their combined successor scope.
        final violations = <String>[];
        final widgetDirs = [
          ..._dartFilesUnder('lib/shared'),
          for (final entry in Directory('lib/features').listSync())
            if (entry is Directory)
              ..._dartFilesUnder('${entry.path}/presentation'),
        ];
        for (final file in widgetDirs) {
          final content = file.readAsStringSync();
          if (content.contains("import 'package:supabase_flutter")) {
            violations.add(file.path);
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'Widgets importing supabase_flutter directly (see ADR-004): $violations',
        );
      },
    );
  });

  group(
    'Architecture Rule 13 -- models must not import Flutter\'s rendering layer',
    () {
      test('no model class extends CustomPainter', () {
        final violations = <String>[];
        for (final file in _modelFiles()) {
          final content = file.readAsStringSync();
          if (content.contains('extends CustomPainter')) {
            violations.add(file.path);
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'Model files declaring a CustomPainter (model->UI violation, see migration-roadmap.md Phase 0): $violations',
        );
      });
    },
  );

  group(
    'Migration Phase 1 / item 4 -- RelationshipProvider is gone; everything depends on CoupleSession',
    () {
      test('no lib/ file has a live code reference to RelationshipProvider', () {
        // RelationshipProvider started as a pass-through facade over
        // CoupleSession (Phase 6b-1) kept alive only so UI files that hadn't
        // converted yet didn't need to change in that phase. The
        // Definition-of-Done sweep's item 4 converted its last direct readers
        // (license/ presentation files, bento_grid.dart, noteit_screen.dart)
        // to CoupleSession directly and deleted relationship_provider.dart
        // outright -- this is the literal exit criterion the item's
        // Definition-of-Done row always promised, finally enforced. Comment
        // lines are skipped deliberately: several files' doc comments
        // accurately narrate RelationshipProvider's history (e.g. "extracted
        // from RelationshipProvider in Phase 5"), which is legitimate
        // documentation, not a regression -- this rule only catches an actual
        // reintroduced import/type/constructor reference.
        final violations = <String>[];
        for (final file in _dartFilesUnder('lib')) {
          for (final rawLine in file.readAsLinesSync()) {
            final line = rawLine.trim();
            if (line.startsWith('//')) continue;
            if (line.contains('RelationshipProvider')) {
              violations.add(file.path);
              break;
            }
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'RelationshipProvider referenced but it was deleted (see migration-roadmap.md item 4): $violations',
        );
      });
    },
  );

  group(
    'Item 3 gap-fix Phase 1 -- the 12 retired domain providers are gone; everything depends on their Riverpod controllers',
    () {
      test(
        'no lib/ file has a live code reference to any of the 12 retired provider class names',
        () {
          // The 12 domain providers (TimelineProvider, BucketListProvider,
          // TimeCapsuleProvider, DailyMoodProvider, GiftReminderProvider,
          // VaultProvider, CalendarProvider, TopicCardsProvider, NoteitProvider,
          // LoveChatProvider, CurrentlyProvider, NotificationPreferencesProvider)
          // each had a complete, faithful Riverpod port under lib/features/<name>/
          // before their UI call sites were ever converted -- once every
          // context.watch<X>()/context.read<X>() site was flipped to
          // ref.watch/ref.read on the corresponding *ControllerProvider, the old
          // lib/providers/*.dart files and their main.dart registrations were
          // deleted outright (see migration-roadmap.md's "Corrected on
          // implementation" note for item 3). Comment lines are skipped
          // deliberately -- several files' doc comments accurately narrate these
          // providers' history (e.g. "Riverpod port of TimelineProvider"), which
          // is legitimate documentation, not a regression -- this rule only
          // catches an actual reintroduced import/type/constructor reference.
          const retiredProviderNames = [
            'TimelineProvider',
            'BucketListProvider',
            'TimeCapsuleProvider',
            'DailyMoodProvider',
            'GiftReminderProvider',
            'VaultProvider',
            'CalendarProvider',
            'TopicCardsProvider',
            'NoteitProvider',
            'LoveChatProvider',
            'CurrentlyProvider',
            'NotificationPreferencesProvider',
          ];
          final violations = <String>[];
          for (final file in _dartFilesUnder('lib')) {
            for (final rawLine in file.readAsLinesSync()) {
              final line = rawLine.trim();
              if (line.startsWith('//')) continue;
              for (final name in retiredProviderNames) {
                if (line.contains(name)) {
                  violations.add('${file.path}: $name');
                  break;
                }
              }
            }
          }
          expect(
            violations,
            isEmpty,
            reason:
                'A retired provider class name was referenced but it was deleted (see migration-roadmap.md item 3): $violations',
          );
        },
      );
    },
  );

  group(
    'Item 3 gap-fix Phase 2 -- ThemeProvider is gone; everything depends on ThemeController',
    () {
      test('no lib/ file has a live code reference to ThemeProvider', () {
        // ThemeProvider (lib/providers/theme_provider.dart) was device-local,
        // not couple-scoped, so it needed a Riverpod controller built from
        // scratch (ThemeController/ThemeState under lib/features/theme/)
        // rather than swapping onto an already-existing port, unlike the 12
        // providers in Phase 1 above. Once every context.watch<ThemeProvider>()/
        // context.read<ThemeProvider>()/Provider.of<ThemeProvider>() site was
        // flipped to ref.watch/ref.read on themeControllerProvider, the old
        // lib/providers/theme_provider.dart file and its main.dart registration
        // were deleted outright (see migration-roadmap.md's "Corrected on
        // implementation" note for item 3). Comment lines are skipped
        // deliberately -- theme_state.dart/theme_controller.dart's own doc
        // comments accurately narrate this port's history (e.g. "Riverpod port
        // of ThemeProvider"), which is legitimate documentation, not a
        // regression -- this rule only catches an actual reintroduced
        // import/type/constructor reference.
        final violations = <String>[];
        for (final file in _dartFilesUnder('lib')) {
          for (final rawLine in file.readAsLinesSync()) {
            final line = rawLine.trim();
            if (line.startsWith('//')) continue;
            if (line.contains('ThemeProvider')) {
              violations.add(file.path);
            }
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'ThemeProvider was referenced but it was deleted (see migration-roadmap.md item 3): $violations',
        );
      });
    },
  );

  group(
    'Item 3 gap-fix Phase 3 -- the provider package is fully removed (item 3 closed)',
    () {
      // Front 4, the last of item 3's four fronts: CoupleSession's core moved
      // off the `provider` package (its ChangeNotifier nature is unchanged --
      // only who constructs/reads it did, via coupleSessionProvider
      // constructing the instance itself instead of a provider-package
      // ChangeNotifierProvider feeding it in). See migration-roadmap.md's
      // "Corrected on implementation" note for item 3, Phase 3.
      test('no lib/ or test/ file imports package:provider/', () {
        // Matches only an actual `import '...package:provider/...';`
        // statement, not this file's own doc comments/reason strings that
        // mention the package name in prose (this test's own source is walked
        // like any other file under test/).
        final importPattern = RegExp(r'''^import\s+['"]package:provider/''');
        final violations = <String>[];
        for (final dir in ['lib', 'test']) {
          for (final file in _dartFilesUnder(dir)) {
            for (final rawLine in file.readAsLinesSync()) {
              final line = rawLine.trim();
              if (importPattern.hasMatch(line)) {
                violations.add(file.path);
              }
            }
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'A file still imports package:provider/, but the provider package was fully removed (see migration-roadmap.md item 3): $violations',
        );
      });

      test('pubspec.yaml no longer lists provider as a dependency', () {
        final content = File('pubspec.yaml').readAsStringSync();
        final hasProviderDependency = RegExp(
          r'^\s*provider:\s',
          multiLine: true,
        ).hasMatch(content);
        expect(
          hasProviderDependency,
          isFalse,
          reason:
              'pubspec.yaml still lists the provider package, but it was fully removed (see migration-roadmap.md item 3)',
        );
      });
    },
  );

  group('Migration Phase 3 -- go_router owns screen-level navigation (ADR-007)', () {
    test('lib/navigator_key.dart no longer exists', () {
      expect(File('lib/navigator_key.dart').existsSync(), isFalse);
    });

    test('notification_service.dart imports no screen file', () {
      // lib/screens/ was dissolved by the feature-first migration: screens now
      // live under lib/features/<f>/presentation/ and the shell under
      // lib/app/shell/. The rule is unchanged -- notification_service must
      // resolve a payload to a route, never reach into UI -- so it now matches
      // those two locations instead of the retired path.
      final content = File(
        'lib/core/notifications/notification_service.dart',
      ).readAsStringSync();
      final violations = RegExp(
        r"import 'package:days_together/(?:features/[a-z_]+/presentation|app/shell)/[^']+';",
      ).allMatches(content).map((m) => m.group(0)!).toList();
      expect(
        violations,
        isEmpty,
        reason:
            'notification_service.dart must resolve payloads to routes, not import screens directly (ADR-007): $violations',
      );
    });

    test(
      'MaterialPageRoute is confined to the three known dialog-shaped call sites',
      () {
        // AddItemDialog, EditItemDialog, and SignatureDrawingDialog are
        // pushed via Navigator.push rather than showDialog, but are
        // conceptually dialogs (no deep-link/back-button target of their
        // own) -- explicitly out of ADR-007's "distinct screens" scope. Every
        // other MaterialPageRoute site was converted to a named go_router
        // route.
        const exceptions = {
          'lib/app/shell/love_story_screen.dart',
          'lib/features/timeline/presentation/pages/memory_detail_screen.dart',
          // TimelineTab's AddItemDialog push, which moved here when
          // love_story_screen.dart was split, then again into
          // TimelineEmptyState when timeline_tab.dart's _buildEmptyState
          // was extracted into its own widget class -- same call site,
          // new file.
          'lib/features/timeline/presentation/widgets/timeline_empty_state.dart',
          // relationship_license_screen.dart's two SignatureDrawingDialog
          // push sites, post-Phase-8 file split:
          'lib/features/relationship/presentation/license/license_screen.dart',
          'lib/features/relationship/presentation/license/edit/edit_license_sheet.dart',
          // Deliberately preserved as plain Navigator (not dialogs, but a
          // provably-safe conversion couldn't be made -- see the inline
          // comments at each site for the specific redirect-fight risk):
          'lib/features/authentication/presentation/pages/create_couple_code_screen.dart',
        };
        final violations = <String>[];
        for (final file in _dartFilesUnder('lib')) {
          final normalized = file.path.replaceAll('\\', '/');
          if (exceptions.any((e) => normalized.endsWith(e))) continue;
          final content = file.readAsStringSync();
          if (content.contains('MaterialPageRoute(')) {
            violations.add(normalized);
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'MaterialPageRoute used outside the known, documented exceptions -- convert to a named Routes.* entry (see migration-roadmap.md Phase 3): $violations',
        );
      },
    );
  });

  group('Migration Phase 4 -- every model is immutable (ADR-003)', () {
    test('no model class declares a non-final instance field', () {
      // Plain line-based scan, not a real parser -- consistent with this
      // suite's stated "no codegen" approach. Tracks brace depth so it only
      // inspects lines at a class's top level (depth 1), skipping method/
      // constructor bodies (depth 2+) where a local variable declaration
      // must not be mistaken for a field. A field declaration is
      // recognized as a line ending in `;` with no `(` on it (ruling out
      // method signatures and constructor initializer lists) that doesn't
      // start with `final`/`static`/`const`/an annotation/a comment.
      final fieldDeclaration = RegExp(
        r'^[A-Za-z_][\w<>?., ]*\s[A-Za-z_]\w*(\s*=\s*[^;]+)?;$',
      );
      final violations = <String>[];

      for (final file in _modelFiles()) {
        final lines = file.readAsLinesSync();
        var depth = 0;
        var inClassAtDepth1 = false;

        for (final rawLine in lines) {
          final line = rawLine.trim();

          if (depth == 1 &&
              inClassAtDepth1 &&
              line.isNotEmpty &&
              !line.startsWith('final ') &&
              !line.startsWith('static ') &&
              !line.startsWith('const ') &&
              !line.startsWith('@') &&
              !line.startsWith('//') &&
              !line.contains('(') &&
              !line.contains('=>') &&
              !RegExp(r'\bget\s').hasMatch(line) &&
              fieldDeclaration.hasMatch(line)) {
            violations.add('${file.path}: $line');
          }

          if (RegExp(r'^\s*(?:abstract\s+)?class\s+\w').hasMatch(rawLine) &&
              depth == 0) {
            inClassAtDepth1 = true;
          }

          for (final char in rawLine.split('')) {
            if (char == '{') {
              depth++;
            } else if (char == '}') {
              depth--;
              if (depth == 0) inClassAtDepth1 = false;
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Mutable field found in a model -- add final and convert call sites to copyWith (see migration-roadmap.md Phase 4): $violations',
      );
    });
  });

  group(
    'Migration Phase 7b -- features depend on each other only through public state (feature-boundaries.md)',
    () {
      test(
        'no lib/features/<A>/** file imports a non-controller/non-state file from lib/features/<B>/**',
        () {
          // feature-boundaries.md's cross-feature rule: a feature may depend on
          // another feature only through that feature's public state (a
          // Riverpod provider intentionally exported), never through a
          // private/internal file path. This is checkable today because every
          // feature's public surface follows one of two file-naming
          // conventions established since Phase 6: `*_controller.dart` (the
          // NotifierProvider) or `*_state.dart` (the typed state it exposes).
          final violations = <String>[];
          final importPattern = RegExp(
            r"import 'package:days_together/features/([a-z_]+)/([^']+)';",
          );

          for (final file in _dartFilesUnder('lib/features')) {
            final normalized = file.path.replaceAll('\\', '/');
            final ownFeatureMatch = RegExp(
              r'^lib/features/([a-z_]+)/',
            ).firstMatch(normalized);
            if (ownFeatureMatch == null) continue;
            final ownFeature = ownFeatureMatch.group(1)!;

            final content = file.readAsStringSync();
            for (final match in importPattern.allMatches(content)) {
              final targetFeature = match.group(1)!;
              if (targetFeature == ownFeature) continue;

              final targetFileName = match.group(2)!.split('/').last;
              final isPublicSurface =
                  targetFileName.endsWith('_controller.dart') ||
                  targetFileName.endsWith('_state.dart');
              if (!isPublicSurface) {
                violations.add('$normalized -> ${match.group(0)}');
              }
            }
          }

          expect(
            violations,
            isEmpty,
            reason:
                "A feature imported another feature's internal file directly instead of its public controller/state (see feature-boundaries.md's cross-feature rule, migration-roadmap.md Phase 7b): $violations",
          );
        },
      );
    },
  );

  group(
    'Migration Phase 5/8 -- SharedPreferences keys are centralized in PrefsKeys (item 14)',
    () {
      test(
        'no lib/ file outside prefs_keys.dart calls a SharedPreferences getter/setter with a raw string literal',
        () {
          // The Definition-of-Done sweep found 2 of 19 in-use keys had never
          // been added to PrefsKeys at all, and several call sites still used
          // raw literals even for keys that already had a constant -- see
          // migration-roadmap.md's Definition-of-Done sweep section. This rule
          // is the promised guard against that regressing silently again.
          final rawLiteralCall = RegExp(
            r"prefs\.(get|set)[A-Za-z]*\('[a-zA-Z_]+'",
          );
          final violations = <String>[];

          for (final file in _dartFilesUnder('lib')) {
            final normalized = file.path.replaceAll('\\', '/');
            if (normalized.endsWith('lib/core/constants/prefs_keys.dart')) {
              continue;
            }
            final content = file.readAsStringSync();
            if (rawLiteralCall.hasMatch(content)) {
              violations.add(normalized);
            }
          }

          expect(
            violations,
            isEmpty,
            reason:
                'SharedPreferences call using a raw string literal instead of a PrefsKeys constant (see migration-roadmap.md item 14): $violations',
          );
        },
      );
    },
  );

  group('partner notifications go through NotificationService', () {
    test(
      'only notification_service.dart invokes the send-push-notification edge function',
      () {
        // Love chat used to call the edge function directly, without a
        // `feature`: the partner's chat-notification toggle was ignored, the
        // tap routed nowhere, and the message text went into the lock-screen
        // body (audit F-19). sendPartnerNotification is the one pathway.
        final violations = <String>[];
        var canonicalFound = false;
        for (final file in _dartFilesUnder('lib')) {
          final normalized = file.path.replaceAll('\\', '/');
          if (!file.readAsStringSync().contains("'send-push-notification'")) {
            continue;
          }
          if (normalized.endsWith(
            'lib/core/notifications/notification_service.dart',
          )) {
            canonicalFound = true;
          } else {
            violations.add(normalized);
          }
        }
        expect(canonicalFound, isTrue, reason: 'canonical call site moved?');
        expect(violations, isEmpty);
      },
    );
  });

  group('feature caches are per-user, not device-wide', () {
    test('no feature controller touches SharedPreferences directly', () {
      // Every feature cache used to be a bare device-wide key
      // ('calendar_events', 'love_chat_messages', ...). Explicit logout wipes
      // all prefs, but the auth listener's signed-out branch -- a server-side
      // revocation, an expired refresh token, an account switch -- clears
      // nothing, so the next account read the previous one's data. Going
      // through ScopedJsonCache makes the key per-user by construction rather
      // than by remembering to purge.
      //
      // license_controller and timeline_controller are exempt: they persist
      // PrefsKeys entries (license fields, the timeline sort order), not a
      // feature cache, and those are already covered by the PrefsKeys rule.
      const exempt = {
        'lib/features/relationship/license_controller.dart',
        'lib/features/timeline/timeline_controller.dart',
      };
      final violations = <String>[];

      for (final file in _dartFilesUnder('lib/features')) {
        final normalized = file.path.replaceAll('\\', '/');
        if (!normalized.endsWith('_controller.dart')) continue;
        if (exempt.any(normalized.endsWith)) continue;
        final content = file.readAsStringSync();
        if (RegExp(r'SharedPreferences\.getInstance\(\)').hasMatch(content)) {
          violations.add(normalized);
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Feature controllers must cache through ScopedJsonCache so the key '
            'is scoped to the signed-in user: $violations',
      );
    });
  });

  group('Supabase table names are centralized in Tables', () {
    test(
      'no lib/ file outside tables.dart passes a raw string literal to .from()',
      () {
        // Table names used to be raw literals at ~85 call sites across 18
        // files, plus ten `tableName` getters. A renamed or mistyped table
        // was a runtime PostgrestException the moment a user hit the
        // feature, never a compile error. Same guard PrefsKeys has, same
        // reason.
        //
        // Storage buckets are deliberately excluded: `storage.from(...)`
        // takes a bucket, and those have their own StorageBuckets
        // constants.
        final rawFromCall = RegExp(r"(?<!storage)\.from\('[a-z_]+'\)");
        final violations = <String>[];

        for (final file in _dartFilesUnder('lib')) {
          final normalized = file.path.replaceAll('\\', '/');
          if (normalized.endsWith('lib/core/constants/tables.dart')) {
            continue;
          }
          if (rawFromCall.hasMatch(file.readAsStringSync())) {
            violations.add(normalized);
          }
        }

        expect(
          violations,
          isEmpty,
          reason:
              'Supabase table passed as a raw string instead of a Tables constant: $violations',
        );
      },
    );

    test('no tableName getter returns a raw string literal', () {
      // tableName drives the realtime subscription, so a typo here fails
      // silently -- the subscription simply never delivers rows.
      final rawGetter = RegExp(r"String get tableName => '[a-z_]+';");
      final violations = <String>[];
      for (final file in _dartFilesUnder('lib')) {
        if (rawGetter.hasMatch(file.readAsStringSync())) {
          violations.add(file.path.replaceAll('\\', '/'));
        }
      }
      expect(
        violations,
        isEmpty,
        reason: 'tableName must use a Tables constant: $violations',
      );
    });
  });

  group('every couple-scoped controller is wired into the session bridge', () {
    test(
      "main.dart's _CoupleSessionBridge updates or invalidates every feature "
      'controller that holds couple data',
      () {
        // _CoupleSessionBridge is the only thing that tells a controller the
        // couple changed: pairing syncs it, unlink and logout purge it. A
        // controller left out never syncs, and keeps the previous couple's
        // data in memory after logout. Nothing fails when that happens, so
        // this rule does.
        //
        // A controller holds couple data if it has a session hook
        // (updateSession / updateFromSession, own or via
        // SupabaseLifecycleNotifier), or is a Notifier provider that depends
        // on coupleSessionProvider (the license, which the bridge
        // invalidates). A plain Provider holds no state -- WrappedController
        // reads the others on demand -- so it needs no bridge line.
        final hook = RegExp(
          r'with\s+SupabaseLifecycleNotifier\b|'
          r'(?:void|Future<void>)\s+update(?:From)?Session\(',
        );
        final declaration = RegExp(
          r'final\s+(\w+Provider)\s*=\s*([\s\S]*?\n\s*\);)',
        );
        final bridge = File('lib/main.dart').readAsStringSync();

        final scoped = <String>[];
        final missing = <String>[];
        for (final file in _dartFilesUnder('lib/features')) {
          final path = file.path.replaceAll('\\', '/');
          if (!path.endsWith('_controller.dart')) continue;
          final content = file.readAsStringSync();
          final hasHook = hook.hasMatch(content);
          for (final m in declaration.allMatches(content)) {
            final name = m.group(1)!;
            final body = m.group(2)!;
            final isNotifier = RegExp(
              r'^(?:Async)?NotifierProvider\b',
            ).hasMatch(body.trimLeft());
            final dependsOnSession = RegExp(
              r'dependencies:\s*\[[^\]]*\bcoupleSessionProvider\b',
            ).hasMatch(body);
            if (!isNotifier || !(hasHook || dependsOnSession)) continue;
            scoped.add(name);
            final wired = RegExp(
              'ref\\s*\\.read\\(\\s*$name\\.notifier\\s*\\)\\s*'
              '\\.update(?:From)?Session\\(|'
              'ref\\s*\\.invalidate\\(\\s*$name\\s*\\)',
            ).hasMatch(bridge);
            if (!wired) missing.add('$name ($path)');
          }
        }

        // Guard against a vacuous pass if the patterns stop matching.
        expect(scoped, contains('timelineControllerProvider'));
        expect(scoped, contains('licenseControllerProvider'));
        expect(scoped, contains('notificationPreferencesControllerProvider'));
        expect(scoped.length, greaterThanOrEqualTo(16));
        expect(scoped, isNot(contains('wrappedControllerProvider')));
        expect(scoped, isNot(contains('themeControllerProvider')));
        expect(
          missing,
          isEmpty,
          reason:
              'Couple-scoped controllers missing from _CoupleSessionBridge in '
              'lib/main.dart -- add ref.read(<provider>.notifier)'
              '.updateSession(session) there: $missing',
        );
      },
    );
  });
  group(
    'Architecture Rule 12 -- shared/ and core/ must not depend on features/',
    () {
      test(
        'no file under lib/shared/ or lib/core/ imports from lib/features/',
        () {
          final violations = <String>[];
          for (final file in [
            ..._dartFilesUnder('lib/shared'),
            ..._dartFilesUnder('lib/core'),
          ]) {
            final content = file.readAsStringSync();
            if (content.contains("package:days_together/features/") ||
                content.contains("../features/")) {
              violations.add(file.path.replaceAll('\\', '/'));
            }
          }
          expect(
            violations,
            isEmpty,
            reason:
                'Files under shared/ or core/ importing from features/ (Architecture Rule 12): $violations',
          );
        },
      );
    },
  );
}
