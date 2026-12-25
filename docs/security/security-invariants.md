# Security invariant register

Each invariant is enforced by the database (or, where it cannot be, by the
client) and pinned by a test. Every invariant that PostgreSQL can enforce has a
pgTAP test under `supabase/tests/`, run with:

```bash
supabase start          # once
supabase db reset       # apply every migration from scratch
supabase test db        # run the pgTAP suite
```

Status reflects the repository after remediation Phase 5 (2026-10-03).
"TODO" means the test exists and runs, marked as a pgTAP TODO: it reports the
known failure without failing the suite, and flips to a passing test the
moment the fix lands.

| ID  | Invariant | Status | Enforced by | Test |
|-----|-----------|--------|-------------|------|
| S01 | Anonymous users cannot execute relationship RPCs; authenticated users can execute only the RPC allowlist. | Enforced | `20261003000100_rpc_privilege_model.sql`, auth guards in `20261003000200` | `001_rpc_privileges.sql` |
| S02 | Users cannot join arbitrary couples by modifying `users.couple_id`. | Enforced | `protect_users_couple_id` trigger (`20260820000000`) | `002_cross_couple_rls.sql`, `006_unlink.sql` |
| S03 | Pairing attempts are rate-limited server-side, failed attempts persist, and a user cannot reset their own counters. | Enforced | `join_relationship_with_code` (`20261003000200`); counters bound to `auth.users` and no client DELETE on `users` (`20261003020000`, re-audit R-01) | `003_pairing.sql` |
| S04 | Pairing and recovery codes use cryptographically secure randomness. | Enforced (no `public` function uses `random()`) | `generate_secure_code` (`20261003000200`), `20261003010200` | `003_pairing.sql`, `005_recovery.sql` |
| S05 | Successful pairing invalidates the pairing credential; concurrent joins cannot both win. | Enforced | conditional slot claim in `join_relationship_with_code` | `003_pairing.sql`, `004_pairing_race.sql` |
| S06 | Unlink invalidates previous recovery authority; re-entry needs a code the remaining partner regenerates afterwards. | Enforced | `20261003010000_unlink_invalidates_recovery.sql` | `006_unlink.sql` |
| S07 | Recovery codes expire from their latest generation time; regeneration clears the lockout and kills the old code. | Enforced | `20261003010200_regenerate_recovery_code_validity.sql` | `005_recovery.sql` |
| S08 | Users cannot modify relationship security fields directly (clients may update only `story_title`, `start_date`, `start_time_hour`, `start_time_minute`). | Enforced | column grants, `20261003010300_couples_mutation_boundary.sql` | `010_couples_mutation.sql` |
| S09 | Users cannot delete a couple directly. | Enforced | `20261003010300` | `010_couples_mutation.sql` |
| S10 | Users cannot mutate another user's FCM token. | Enforced | `20261003000300_fcm_token_ownership.sql` | `008_fcm_tokens.sql` |
| S11 | Local account data cannot cross authenticated identities. | Enforced (client) | `SessionDataWiper` on logout, auth session gone, account switch, deletion; couple scope on unlink | `test/account_isolation_test.dart`, `test/session_data_wiper_test.dart` |
| S12 | Logout unregisters the device's FCM token before losing authorization; the next account always re-registers. | Enforced. A sign-out made elsewhere (no JWT left) invalidates the device's token at Firebase when the app notices (`forgetDevice`), and the push function sends only to someone with a live session, deleting the tokens of anyone without one (audit F-11). | `CoupleSession.logout`, per-user sync state in `NotificationService`, `prune_push_tokens_if_signed_out` (`20261206140000`) | `test/account_isolation_test.dart`, `supabase/tests/020_push_requires_live_session.sql`, `supabase/tests/008_fcm_tokens.sql` |
| S13 | Cross-couple feature data remains inaccessible through RLS. | Enforced | `is_member_of_couple` policies | `002_cross_couple_rls.sql` |
| S15 | Only the couple's current members can join its presence channel (private Realtime channel). | Enforced. Verified against the real Realtime server: members join and see each other; outsiders are refused, and a public join to the same topic sees nothing. | `20261003030000_private_couple_presence.sql`, `PartnerPresence` joins as private | `supabase/tests/011_realtime_presence.sql`, `test/partner_presence_test.dart`, `test/e2e/realtime_e2e_test.dart` |
| S14 | Storage objects require authenticated couple membership. | Enforced in migrations. The **remote** project must still be verified (see `manual-actions.md`). | `20261003000000_enforce_private_storage_buckets.sql` + couple-path storage policies | `009_storage.sql` |
| S16 | Deleting a couple queues all of its stored photos for removal; deleting a user queues that user's avatars. The queue is service-role only. | Enforced in migrations. pg_cron runs `storage-cleanup` hourly (`20261206090000`), authenticating with a Vault token that never leaves the database; each environment sets the function's URL as the Vault secret `storage_cleanup_url` (see `manual-actions.md`). An entry waiting over a day logs a Postgres warning. Verified end to end locally: real Storage API uploads, account deletion, function run, objects gone, unrelated object kept. | `20261003060000_storage_cleanup_queue.sql`, `20261206090000_schedule_storage_cleanup.sql`, `supabase/functions/storage-cleanup` | `007_account_deletion.sql`, `017_storage_cleanup_schedule.sql` |
| S17 | A gift reminder is visible to, and changeable by, only the partner who created it -- not the other partner. | Enforced. Residual: as for every Realtime table, a delete event (primary key only, no title) can reach a subscriber RLS would otherwise exclude. The client also sends no partner push or activity entry for gifts. | `20261130000000_private_gift_reminders.sql` (`created_by` + creator-only policies) | `014_private_gift_reminders.sql`, `test/e2e/realtime_e2e_test.dart` |
| S18 | A time capsule's message is unreadable through the API until it is opened, and it cannot be opened or re-dated before its open date. Chat, note-it and memory-note writes are rate limited per user (RL429). | Enforced. Lived only in production until 2026-12-05; now in migrations. Residual: the unlock allows 14 hours of timezone slack. | `20261205120000_capture_production_only_schema.sql` (`time_capsule_messages`, `seal_`/`guard_time_capsule_*`, `consume_write_quota`) | `015_production_parity.sql` |
| S19 | Inside a couple, only an item's author edits or deletes it. Messages, moods and note-its can't be written under the partner's name. Memory notes are stamped with their author, and the partner's can't be removed or rewritten. For memories, bucket list items, calendar events, time capsules and custom topic cards, the partner can only file a deletion request, which only the author resolves. Shared state (completion, order, pins, likes, opening a capsule) stays open to both. | Enforced. Residual: rows from before authorship was recorded, or whose author deleted their account, stay open to both. | `20261205130000_authorship_and_deletion_requests.sql` (split policies, `guard_timeline_comments`, `enforce_author_only_edits`, `deletion_requests`, `request_deletion`, `resolve_deletion_request`) | `016_authorship.sql` |
| S20 | A partner notification says only what happened, never what anyone wrote, and each user can send at most 30 a minute. The push function picks the text from its own catalog (the request's title, body and data are ignored), accepts requests up to 4 KB, and counts sends per verified sender. | Enforced; live in production since 2026-12-06 (function v6). `consume_write_quota_for` is service-role only, so no one can spend another user's quota. | `supabase/functions/send-push-notification` (`notices.ts`), `20261206120000_push_rate_limit.sql` | `018_push_rate_limit.sql`, `notices.test.mjs`, `test/partner_notice_test.dart` |
| S21 | A photo is shown only if it authenticates under the couple key (AES-256-GCM tag). An image stored unencrypted, altered, or encrypted under another key is refused, never displayed as genuine. | Enforced (audit F-14). The plaintext fallback for pre-encryption photos was removed; production held none. | `PhotoEncryptionService.decryptForDisplay`, used by `StorageImageBuilder` | `test/photo_encryption_service_test.dart` |
| S22 | The couple photo key's backup is readable and writable only by the couple's two members, through RPCs, and only for the couple's current recovery code. It is sealed on the device under the recovery code's secret half (Argon2id, AES-256-GCM bound to the couple id), so the server never holds what opens it. It is deleted whenever the recovery code changes or is cleared. | Enforced (audit F-05). Codes made before S23 were server-generated. | `couple_key_backups` (service-role only), `store_couple_key_backup`, `get_couple_key_backup`, trigger `couple_key_backup_follows_recovery_code`; `CoupleKeyBackup`, `PairingService` | `supabase/tests/022_couple_key_backup.sql`, `test/couple_key_backup_test.dart`, `test/pairing_service_test.dart` |
| S23 | The server never generates or receives a recovery code's secret half: the app makes it and sends only its verifier, SHA-256 of the tagged secret, which the server bcrypts. Recovery sends the lookup half and the verifier. Only a code issued before this (scheme 1, server-generated) is ever sent whole, and only after the server answers FULL_CODE_REQUIRED, which is not counted as a failed attempt. | Enforced (20261206170000). Older app versions still get server-made codes. | `couples.recovery_code_scheme`; `create_relationship_workspace`, `regenerate_recovery_code` and `recover_relationship_with_code` with `p_recovery_verifier`; `recovery_verifier()` (no client access); `RecoverySecret`, `PairingService` | `supabase/tests/023_client_held_recovery_secret.sql`, `test/recovery_secret_test.dart`, `test/pairing_service_test.dart` |
| S24 | Only the person who uploaded a stored photo can replace or delete the file. Both partners read every photo; the partner's route to removing one is a deletion request (S19). | Written, **not yet applied to production** (web audit S-01). Residual: files with no recorded uploader stay open to both. | `20261225100000_photo_files_belong_to_uploader.sql` (storage update and delete policies check `owner_id`); `storage-cleanup` removes files after an approved deletion | `supabase/tests/024_photo_file_ownership.sql` |
| S25 | Each partner writes only their own daily answer, simultaneous answers both survive, and the first answer fixes the day's question. | Written, **not yet applied to production** (web audit S-02, S-03). Needs no app update: a client writing the whole object back has only its own entry taken. | `20261225100100_daily_answers_belong_to_author.sql` (`keep_partner_daily_answer` trigger, split policies, no client delete) | `supabase/tests/025_daily_answer_ownership.sql` |

Not numbered above but also pinned:

- **Account deletion (F-08)**: any user, including a couple's only or last
  remaining member, can delete their account
  (`20261003010100_fix_last_member_account_deletion.sql`,
  `007_account_deletion.sql`). The couple's storage objects are queued for
  removal (S16, Phase 7).
- **Email-independent slots (F-24)**: a valid recovery code only ever claims
  an empty slot; couples store no email addresses
  (`20261003010400_remove_email_slot_assignment.sql`, `005_recovery.sql`).

Also pinned in Phase 2:

- **Partner notifications use one pathway (F-19)**: only `NotificationService`
  calls the `send-push-notification` edge function, so the partner's
  per-feature preferences and tap routing always apply. Chat pushes carry no
  message text (`test/architecture_test.dart`).
- **No Android backup or device transfer of app data (F-22)**
  (`test/android_backup_test.dart`).

Also pinned in Phase 3:

- **Partner key pinning (R-03 / F-14)**: a device trusts the first public key
  it sees for its partner in a couple, and never wraps the photo key for, or
  accepts one from, a *different* key until the user confirms after comparing
  the safety number on the relationship profile screen
  (`test/partner_key_pinning_test.dart`, `test/partner_key_security_card_test.dart`).
  Limitation: trust on first use. A key substituted *before* the first
  exchange is only caught by comparing safety numbers.

Also pinned in Phase 4 (session-change correctness, not access control):

- **No stale writes after an account or couple change (F-15)**: every
  lifecycle controller's load drops its result if the session changed while it
  was in flight (`SupabaseLifecycleNotifier.isStale`). The same applies to the
  notification-preferences load. Covered by `test/lifecycle_staleness_test.dart`,
  including a scan that every lifecycle controller uses the guard.
- **Realtime recovers from `removeAllChannels()` (F-16)**: the shared streams
  end and controllers re-subscribe with backoff, instead of staying silently
  dead until restart (`test/lifecycle_staleness_test.dart`).

Also pinned in Phase 5 (performance; verified against the real Realtime
server in `test/e2e/realtime_e2e_test.dart`):

- **love_notes uses row-level realtime (F-18)**: chat and note-its receive
  individual insert/update/delete changes instead of the whole table on every
  launch, reconnect and message (measured at about 7.7 MB per launch for a couple
  two years in). The snapshot loads only once Postgres confirms the change feed,
  because Realtime drops changes committed before that point.
- **Known residual (Supabase platform behaviour)**: Realtime does not apply RLS
  to DELETE events. Anyone subscribed with a couple's id can learn that a
  `love_notes` row of that couple was deleted, and when: the event carries the
  row's id only, with no content, sender or type. This was the same with the
  earlier `.stream()` implementation. Avoiding it entirely would need a move
  to private broadcast channels fed by database triggers.

Also pinned in Phase 7 (cleanup):

- **Push delivery hygiene (F-20)**: `send-push-notification` sends to all of
  the partner's devices in parallel, reuses one OAuth token per worker, prunes
  only tokens FCM reports as 404 / `UNREGISTERED`, returns counts instead of
  the partner's device tokens (it used to echo them back to the sender), and
  returns a generic error body on failure. The helpers are unit-tested
  (`supabase/functions/send-push-notification/fcm.test.mjs`). The send path
  itself has not been run against real FCM.
- **Release builds need the real signing key (F-23)**: `bundleRelease` /
  `assembleRelease` fail without `android/key.properties`, unless
  `ALLOW_DEBUG_SIGNED_RELEASE=true` is set for a local check.
- **Infinite scroll for the growing lists**: the timeline (10 at a time),
  chat history (newest 100, then 50 older per scroll) and the scrapbook
  history grid (20 at a time) page with keyset cursors (no gaps or repeats on
  tied timestamps), one request in flight at a time, automatic loading paused
  after a failure until the user retries, and a shared loading / error /
  end-of-list footer (`PagingStatus`, `PagedListFooter`). Live updates stay
  row-level. Screens that need data by date or id load it outside the page
  window: the calendar by month, Wrapped by year, a tapped notification by
  memory id (`MemoryRouteScreen`), and chat by referenced note id. Counts come
  from server-side queries. Covered by `test/timeline_paging_test.dart`,
  `test/chat_paging_test.dart`, `test/noteit_paging_test.dart`,
  `test/paging_widgets_test.dart` and, against the real server,
  `test/e2e/realtime_e2e_test.dart`. Not paged on purpose: bucket list, gift
  reminders, time capsules, calendar events (small, hand-curated sets whose
  screens show totals), the note-it canvas, love-tap streaks and topic cards.
- **Legacy objects dropped**: `failed_recovery_attempts` and
  `get_user_couple_id(uuid)` (`20261003050000_drop_legacy_objects.sql`).

## Rules for new client code

- A new `SupabaseLifecycleNotifier` load must capture `sessionGeneration`
  before its first await and return if `isStale(generation)` before writing
  state or cache. `lifecycle_staleness_test.dart` fails otherwise.
- New SharedPreferences data is wiped on every identity exit by default
  (`SessionDataWiper` keeps an allowlist). Add a key to
  `SessionDataWiper.deviceScopedKeys` only if it is genuinely device chrome.
  Add couple-scoped stores to `coupleScopedKeys` or `coupleScopedPrefixes` so
  that unlink removes them. A new `ScopedJsonCache` that misses a prefix fails
  `session_data_wiper_test.dart`.

## Rules for new migrations

- A new `SECURITY DEFINER` function must `REVOKE ALL ... FROM PUBLIC, anon,
  authenticated` and grant `authenticated` explicitly only if it is a client
  RPC. `001_rpc_privileges.sql` enumerates `pg_proc` and fails otherwise.
- A function that records a failed attempt must **return** a failure result,
  never `RAISE` after the write (that rolls the write back).
- When `CREATE OR REPLACE` rewrites a function, diff the result against the
  previous *live* definition (the latest migration that defined it). Three
  past regressions came from copying an older body.
- Never change production's schema from the dashboard or the SQL editor: every
  change is a migration. `.github/workflows/schema-drift.yml` fingerprints
  production against the migrations daily (`supabase/scripts/schema_fingerprint.sql`)
  and fails on any difference. Production once ran rate limits and capsule
  sealing that no migration created, and lacked a trigger one did.
