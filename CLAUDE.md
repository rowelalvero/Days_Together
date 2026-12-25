# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

**Days Together** is a Flutter app (Dart SDK ^3.10.0) for couples: a shared relationship timeline, calendar, bucket list, note-its, love chat, AI-generated love letters, time capsules, daily moods, topic cards, a relationship "license", and a year-in-review "Wrapped". It's backed by Supabase (Postgres + Realtime + Auth + Storage + Edge Functions).

State management is **Riverpod** (`flutter_riverpod` 3.x) and routing is **go_router** 17.x. Every feature is scoped to exactly two paired users (a "couple").

## Common commands

```bash
flutter pub get                    # install dependencies
flutter run                        # run on connected device/emulator
flutter test                       # run all tests
flutter test test/some_test.dart   # run a single test file
flutter test test/architecture_test.dart   # the architectural guardrails (see below)
flutter test --exclude-tags a11y-sweep   # skip test/_a11y_sweep/ (copies of tests + a11y guideline checks; see dart_test.yaml)
flutter analyze                    # static analysis (flutter_lints via analysis_options.yaml)
dart format lib/ test/             # both are formatted; keep them that way
supabase start && supabase db reset   # local Postgres with every migration applied
supabase test db                   # pgTAP security suite (supabase/tests/) -- see docs/security/security-invariants.md
# Realtime end-to-end tests against the real local server (skipped without these env vars):
eval "$(supabase status -o env | grep -E '^(API_URL|ANON_KEY)=')"
E2E_SUPABASE_URL="$API_URL" E2E_SUPABASE_ANON_KEY="$ANON_KEY" flutter test test/e2e/   # Realtime + concurrent memory edits
flutter build appbundle            # Android release build
flutter build ipa                  # iOS release build
```

### Environment configuration

Supabase/Google OAuth credentials are compile-time `--dart-define` values consumed by [lib/app/config/app_config.dart](lib/app/config/app_config.dart), each with a hardcoded fallback (the Supabase anon key is safe to expose — access is enforced by Postgres RLS policies, not by key secrecy). To point at a different backend:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key \
  --dart-define=GOOGLE_CLIENT_ID_WEB=your-google-web-client-id \
  --dart-define=GOOGLE_CLIENT_ID_IOS=your-google-ios-client-id
```

Never put a Supabase `service_role` key in the client. See [BUILD_AND_RUN.md](BUILD_AND_RUN.md) for the VS Code `launch.json` equivalent.

### Supabase backend

- [supabase/migrations/](supabase/migrations/) is the source of truth for schema, RLS policies, and RPCs — sequential, timestamp-named SQL files. **Never edit an already-applied migration; add a new one.** (An unapplied migration that failed to push is fair game to fix in place.) Never change production's schema from the dashboard either: the `Schema drift` workflow ([.github/workflows/schema-drift.yml](.github/workflows/schema-drift.yml)) compares production against the migrations with [supabase/scripts/schema_fingerprint.sql](supabase/scripts/schema_fingerprint.sql) and fails on any difference.
- [supabase/functions/](supabase/functions/) holds Edge Functions: `send-push-notification` (partner pushes) and `storage-cleanup` (drains `storage_cleanup_queue` through the Storage API; pg_cron calls it hourly with a Vault token, so it is deployed with `verify_jwt = false` and checks its caller itself -- the service-role key or that token). Their pure helpers have Node tests: `node --test "supabase/functions/**/*.test.mjs"`.
- Tables: `users`, `couples`, `couple_key_exchanges`, `timeline_items`, `bucket_list`, `calendar_events`, `moods`, `daily_questions`, `gift_reminders`, `love_notes`, `love_taps`, `license_details`, `topic_cards`, `topic_card_likes`, `time_capsules`, `user_fcm_tokens`, `user_notification_preferences`, `deletion_requests` (a partner's request to delete the other's item; only its author resolves it -- invariant S19), plus the rate-limiting/bookkeeping tables `failed_pairing_attempts`, `pairing_attempt_failures`, `user_recovery_attempts`, `storage_cleanup_queue`, `write_rate_limits`, `time_capsule_messages` (sealed capsule text until it's opened) and `couple_key_backups` (the photo key sealed under the recovery code; invariant S22) -- all service-role only.
- Storage buckets: `avatars`, `timeline`, `love-notes` (see `StorageBuckets` in [lib/core/storage/storage_url_service.dart](lib/core/storage/storage_url_service.dart)).
- RLS is the actual security boundary: every table's policies key off `couple_id` so only the two paired partners can read or write a couple's rows -- except `gift_reminders`, which are private to their creator (`created_by`; invariant S17). When adding a feature/table, a migration with correct RLS is not optional.
- Supabase blocks direct SQL DML against the `storage` schema. Deleting stored objects is a Storage API operation (`supabase storage rm ss:///bucket/prefix -r --experimental --yes`), not something a migration can express.

## Required workflow: Graphify first

Every code change and every question about how code connects starts here. Skip it only for a small, isolated question that one file answers.

The graph is `graphify-out/graph.json` (gitignored). It covers `lib/` only. `.github/`, `android/`, `ios/`, `supabase/`, `test/` and `docs/` are not in it, so read those directly, and say that you did.

1. **Before investigating.** If the graph exists, query it (`graphify query "..."`, `graphify path "A" "B"`, `graphify explain "X"`) before searching the repo. Don't rebuild it unnecessarily. If it is missing and the task is more than a lookup, build it with `/graphify`.
2. **Before changing code**, use the graph to find:
   - the entry points and execution paths;
   - the classes, functions and providers involved;
   - their callers and what depends on them;
   - shared components, where a change can cause regressions elsewhere;
   - the tests that cover them.
3. **Verify in source.** Read the files the graph points to. An `INFERRED` or `AMBIGUOUS` edge is a lead to check, not a fact: only what you read in the code counts as behavior.
4. **While implementing**, keep these rules:
   - Follow the architecture in this file.
   - Make focused changes rather than broad refactors.
   - Check every consumer of a shared module you touch.
   - Don't duplicate logic that already exists.
   - Keep business logic in the controller or service layer, or behind RLS and RPCs on the server.
   - Don't change an API contract unless asked.
5. **After implementing:**
   - Run the relevant tests and `flutter analyze`.
   - If the change added, moved or removed files or symbols, refresh the graph with `/graphify --update`.
   - Review any unexpected new dependency, and confirm that every consumer you found still works.
   - Record any new architectural constraint here.
6. **Report** every substantial task in six parts:
   1. What the graph showed.
   2. What the source confirmed.
   3. Which modules and dependencies are affected.
   4. What changed.
   5. Which tests ran, and their results.
   6. Remaining risks and open questions.

The graph is an aid, not proof. A clean graph never makes a change safe, complete or production-ready. Tests, analysis, running the app and security review do.

## Architecture

`lib/` is feature-first with four top-level directories. **Do not add global `screens/`, `models/`, `services/`, or `providers/` folders** — those were dissolved and the architecture test guards against their return in spirit.

```
lib/
├── app/            # application composition, not business logic
│   ├── config/     # AppConfig (dart-define plumbing)
│   ├── router/     # app_router.dart (go_router) + route_names.dart
│   ├── shell/      # LoveStoryScreen — the four-tab scaffold + its tabs
│   └── theme/      # theme_manager.dart (LoveStoryTheme) + app_typography.dart
├── core/           # infrastructure several unrelated features need
│   ├── session/    # CoupleSession, key exchange, presence, SessionDataWiper
│   ├── network/    # Supabase clients, RealtimeSubscriptionManager
│   ├── storage/    # StorageUrlService, EncryptedStorageService, local persistence
│   ├── security/   # KeyManagementService, PhotoEncryptionService (E2EE)
│   ├── riverpod/   # SupabaseLifecycleNotifier
│   ├── ui/         # material.dart / cupertino.dart -- the only SDK UI-library imports (see below)
│   ├── notifications/, permissions/, activity/, constants/, errors/, models/, utils/
├── features/       # one directory per business feature (see lib/features/README.md)
└── shared/         # cross-feature widgets (shared/widgets/) and data contracts (shared/models/)
```

**Import Material via `package:days_together/core/ui/material.dart` (and Cupertino via `core/ui/cupertino.dart`), never `package:flutter/material.dart` / `cupertino.dart` directly.** Flutter 3.47 deprecated the latter for `package:material_ui`, a separate copy of Material that none of our dependencies use yet, so migrating would run two Material libraries side by side. [lib/core/ui/material.dart](lib/core/ui/material.dart) re-exports the SDK library (as `cupertino.dart` does Cupertino) -- the codebase's only suppressed deprecations; when go_router, riverpod and the other dependencies have moved, switch those exports to `material_ui` / `cupertino_ui`.

### Session and the lifecycle system

The entire app hangs off one couple relationship. [lib/core/session/couple_session.dart](lib/core/session/couple_session.dart) (`CoupleSession`, a `ChangeNotifier`) owns auth state, both partners' profile data, pairing/recovery codes, and the `users`/`couples` realtime streams. It mirrors state to `SharedPreferences` for instant offline resume.

It was split up in audit F-16. Two pieces have moved out: pairing and recovery to `PairingService` ([lib/core/session/pairing_service.dart](lib/core/session/pairing_service.dart)), and profile, avatar and couple-detail writes to `ProfileWriter` ([lib/core/session/profile_writer.dart](lib/core/session/profile_writer.dart)). Neither holds state, and both reach Supabase only through `CoupleService` and `ProfileService`. They do the work and `CoupleSession` applies the result to its fields and preferences. Add new pairing or profile writes there, not to `CoupleSession`.

It lives in `core/`, not in a feature, because `core/riverpod/supabase_lifecycle_notifier.dart` depends on it and most feature controllers read it — a feature home would invert the "core must not import features" rule.

`_CoupleSessionBridge` in [lib/main.dart](lib/main.dart) is the single subscription to `CoupleSession`. On every change it pushes into the hub controllers (`session`, `workspace`, `profile`, `presence`, `license`) via `updateFromSession`, and into every domain controller via `updateSession`.

Feature controllers mix in `SupabaseLifecycleNotifier<T>` ([lib/core/riverpod/supabase_lifecycle_notifier.dart](lib/core/riverpod/supabase_lifecycle_notifier.dart)), which requires:

- `String get tableName` — the Supabase table to subscribe to
- `Future<void> syncInitialData()` — called on pair/repair, under a timeout
- `Future<void> purgeCache()` — called on disconnect/logout
- `void onRealtimeData(List<Map<String, dynamic>>)` — realtime rows (or, with `usesRowChanges`, `onRowChange` for individual insert/update/delete events)

Pair/unlink/logout propagate through the bridge: each controller's `updateSession` sees the couple id change and syncs or purges. Async loads capture `sessionGeneration` and drop their result if `isStale(generation)`. Local data is wiped by `SessionDataWiper` ([lib/core/session/session_data_wiper.dart](lib/core/session/session_data_wiper.dart)) — account-wide on logout/account switch/deletion, couple-scoped on unlink. It is an allowlist: a new `SharedPreferences` key is wiped on logout unless it is listed in `deviceScopedKeys`.

### Realtime subscription multiplexing

[lib/core/network/realtime_subscription_manager.dart](lib/core/network/realtime_subscription_manager.dart) deduplicates Supabase Realtime subscriptions: everything asking for the same `tableName_coupleId` shares one broadcast stream and one underlying Postgres changes subscription (opened on first listener, torn down on last). Don't subscribe to Supabase tables directly — go through this manager (`SupabaseLifecycleNotifier.initRealtime()` already does).

### Adding a couple-scoped feature

```
lib/features/<feature>/
├── <feature>_controller.dart   # the feature's PUBLIC surface (Riverpod Notifier)
├── <feature>_state.dart        # the typed state it exposes
├── data/                       # repositories, datasources, sync managers
├── domain/entities/            # models (all-final; see Rule below)
└── presentation/
    ├── pages/                  # screens
    └── widgets/                # this feature's own widgets
```

Use only the layers the feature actually needs — layering is not applied ceremonially. Controllers and state stay at the **feature root**, not under `presentation/providers/`: they are the feature's public API and they own REST sync and realtime, so they aren't purely presentational.

Then: declare the provider with `dependencies: [coupleSessionProvider]`, wire its `updateSession` into `_CoupleSessionBridge` in `main.dart` (the architecture test fails if you forget), and add a route in [lib/app/router/route_names.dart](lib/app/router/route_names.dart) + [lib/app/router/app_router.dart](lib/app/router/app_router.dart).

### Cross-feature rule

A feature may depend on another feature **only** through that feature's `*_controller.dart` or `*_state.dart`. Reaching into another feature's `presentation/`, `data/`, or `domain/` fails the architecture test.

Anything genuinely shared goes up, not sideways: `core/` for infrastructure, `shared/` for cross-feature widgets and the data contracts more than one feature speaks. **`core/` and `shared/` must never import from `features/`.**

### Architecture test

[test/architecture_test.dart](test/architecture_test.dart) mechanically enforces 11 groups of invariants and fails the build on violation. Among them: UI must not import `supabase_flutter`; models must be immutable and must not import Flutter's rendering layer; `core/`/`shared/` must not import `features/`; cross-feature imports must go through controller/state; `SharedPreferences` keys must be centralized in `PrefsKeys`; go_router owns screen-level navigation (`MaterialPageRoute` is confined to a documented allowlist of dialog-shaped call sites).

If a change breaks one of these, fix the code — or, when a path genuinely moved, retarget the rule's path glob while preserving its strength. Don't weaken or delete a rule to get green.

### Routing

[lib/app/router/app_router.dart](lib/app/router/app_router.dart) owns navigation. `appRedirect` is the single place that decides where an in-flight navigation lands, driven by `computeSessionStage()` in `couple_session.dart` (`loading` / `unauthenticated` / `needsWorkspace` / `needsCouple` / `needsGenesis` / `needsAvatar` / `needsNewPassword` / `ready`; `needsNewPassword` comes first for a session a password-reset link opened, until the user sets one). Add new onboarding states there rather than introducing a second redirect mechanism.

### E2EE photo encryption

Photo uploads are end-to-end encrypted: X25519 key agreement + HKDF-SHA256 with domain separation, AES-256-GCM with fresh nonces. `KeyManagementService` and `PhotoEncryptionService` ([lib/core/security/](lib/core/security/)) hold the primitives; `EncryptedStorageService` ([lib/core/storage/](lib/core/storage/)) wraps every upload call site (avatars, note-its, timeline photos). `CoupleKeyExchange` ([lib/core/session/couple_key_exchange.dart](lib/core/session/couple_key_exchange.dart)) handles wrapping the couple key for the partner's device and unwrapping theirs. `CoupleKeyBackup` ([lib/core/security/couple_key_backup.dart](lib/core/security/couple_key_backup.dart)) seals the couple key under the recovery code's secret half so a new phone can unlock it (audit F-05). `PairingService` makes the backup whenever a recovery code is created or regenerated, and never replaces a key a device already holds. The recovery code's secret half is made on the device (`RecoverySecret`); the server gets only its verifier (invariant S23), so never pass a recovery secret to an RPC.

### Native platform integration

- [lib/core/notifications/notification_service.dart](lib/core/notifications/notification_service.dart) + Firebase Messaging handle push. FCM tokens sync to Supabase per-user; partner notifications go through the `send-push-notification` edge function, which takes only a `PartnerNotice` name and picks the text itself (never what anyone wrote; invariant S20) -- a new notice goes in both `partner_notice.dart` and the function's `notices.ts`. It resolves payloads to **routes**, never importing a screen.
- Five themes (Midnight Ink, Harbor Blue, Rose Quartz, Violet Dusk, Keepsake Paper) plus a user-defined Custom theme live in [lib/app/theme/theme_manager.dart](lib/app/theme/theme_manager.dart), served through `themeControllerProvider`. Each preset is a flat, faintly tinted neutral ramp plus one accent; only Custom paints a real gradient. `GlassContainer` is the shared flat card surface (no blur), `AppTypography` normalizes weights (Instrument Sans for UI, Spectral for headlines and written content, JetBrains Mono for figures), and `DateStamp` ([lib/shared/widgets/date_stamp.dart](lib/shared/widgets/date_stamp.dart)) is the one signature detail, reserved for dates that are the content. `GlassContainer(sheet: true)` is the opaque surface for the root of a sheet or dialog (the card fill is translucent); open sheets with `showAppBottomSheet` and pick dates/times with `showWheelDatePicker` / `showWheelTimePicker` (all in `lib/shared/widgets/`). Other shared components: `AttachmentUpload`, `PhotoFolder`, `BloomMenu`, `SwipeToDelete`, `PullToRefresh`, `StatefulButton`, `InlineRangeSlider`, `ScrollReveal`, `ActionSwapButton`, `AppCheckbox` -- animated ones honor reduce motion.

### Crash reporting

Uncaught errors go to Firebase Crashlytics through `CrashReporter` ([lib/core/errors/crash_reporter.dart](lib/core/errors/crash_reporter.dart)); `main.dart`'s `FlutterError.onError` and `PlatformDispatcher.onError` feed it. Every report is scrubbed by `scrubReportText` (emails, tokens, URL query values, ids), sent as its type plus that text, never the original object, and carries no user identifier -- keep it that way: never call `setUserIdentifier` or add custom keys with user data. Report an unexpected failure you catch with `CrashReporter.instance.recordError(e, st, reason: '<where, no user data>')`; expected conditions (offline, timeouts) stay `debugPrint`. Debug builds send nothing. Log only with `debugPrint`: `main()` makes it silent in release builds (`silenceDebugPrintInRelease`, audit F-17), so never log with a bare print call or `dart:developer`.

### Privacy policy

[legal/privacy-policy.html](legal/privacy-policy.html) is the published policy (GitHub Pages, `gh-pages` branch; `AppConfig.privacyPolicyUrl`), linked from the auth screen and Settings. It says only photos are end-to-end encrypted, names every outside service, and describes retention as it actually works. A change to what the app stores, who sees it, or which services receive data must update it in the same change.

## Testing notes

CI (`.github/workflows/ci.yml`) runs all of the above on every push and PR: format, analyze and `flutter test`; then a real Supabase stack with `supabase db reset`, `supabase test db` and the Realtime e2e tests; a debug-signed Android release build; and an OSV-Scanner check of `pubspec.lock` and `package-lock.json` (Dependabot proposes the updates). Its `FLUTTER_VERSION` must satisfy the `flutter:` minimum in `pubspec.lock`, or `flutter pub get` fails and nothing else runs.

Tests live in [test/](test/). Conventions worth copying:

- `SharedPreferences.setMockInitialValues({})` in `setUp`, plus mocked platform channels where a service touches one (see [test/hydration_fixture_test.dart](test/hydration_fixture_test.dart)).
- Controller tests use `ProviderContainer(overrides: [coupleSessionProvider.overrideWithValue(CoupleSession())])` and a `container.listen(...)` to keep an `autoDispose` provider alive.
- To seed a controller with fixed state, subclass it and override `build()` — no Supabase client or realtime subscription involved. See [test/daily_mood_bento_card_test.dart](test/daily_mood_bento_card_test.dart) for the widget-test version.
- `ProviderScope(overrides: [...])` is the only fake-injection mechanism; `mockito`/`mocktail` are deliberately absent.
- Never hit real Supabase from a test.

When writing a test that asserts something is *absent*, also assert something is *present*, so the test can't pass vacuously on a failed build.

## Web companion (`web-app/`)

A Next.js client of the same Supabase backend; commands and layout are in [web-app/README.md](web-app/README.md). `web/` is Flutter's own web target, not this.

- `supabase/migrations/` stays the only schema source. The web app adds no tables of its own.
- It uses Clean Architecture with constructor injection, unlike `lib/` ([ADR-014](docs/architecture/adr/ADR-014-web-companion-architecture.md)). Don't carry either style into the other.
- `web-app/src/core/contract.test.ts` fails when a value both clients share (notice names, calendar event types, moods, daily questions, notification switches, the presence channel) changes on one side, or when a table the web follows live leaves the `supabase_realtime` publication.
- Web sign-out must pass `scope: 'local'`; the library default signs the phone out too.
- Every web page calls `requireStage()` itself; its layout's call doesn't run again between pages. RLS stays the access boundary.
- The web reads and writes the phone's photo format (AES-256-GCM, nonce first) with the key from the recovery-code backup. Changing either format on the phone breaks the web. The web never creates or replaces the key.

## Further reading

[docs/architecture/](docs/architecture/) holds the ADRs and the design docs (`feature-boundaries.md`, `state-management.md`, `testing-strategy.md`, `realtime-architecture.md`, and others). They are detailed and mostly accurate, but predate some later changes — notably they still describe the Secret Vault and Home Screen Widget features, both of which were removed outright. Treat this file as the current map and those as background.
