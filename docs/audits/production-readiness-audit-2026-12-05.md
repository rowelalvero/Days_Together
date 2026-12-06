# Days Together — production readiness audit

**Date:** 2026-12-05 · **Commit audited:** `4ab2127` (master) · **Mode:** read-only; no files, schemas or data were changed.

## How this audit was done, and its limits

- **Repository:** https://github.com/rowelalvero/Days_Together (the brief names `rowelalvero/ashwel_anniversary`; that is the local Supabase project id, not the repo — the same codebase).
- **Live database evidence (local stack, rebuilt from the repo's 56 migrations):** effective RLS state, every policy, every function's definition and grants, column grants, triggers, storage and Realtime policies, all read from `pg_catalog` / `pg_policies` / `information_schema`. Access-control claims were **executed** as an authenticated user inside a transaction that was rolled back.
- **Production evidence (read-only queries through the Supabase MCP; no writes):** migration count, table list, column list, triggers, function definitions, Supabase security advisors. Production holds 2 users and 2–3 couples.
- **Automated checks run today:** `flutter analyze` clean; `flutter test --exclude-tags a11y-sweep` 735 pass; `supabase test db` 14 files / 314 tests PASS; edge-function tests 6/6 pass.
- **Not done:** no load testing (scalability figures are estimates); no device testing in this pass (a two-device E2E was run earlier today, see `docs/testing/e2e-report-2026-12-05.md`); production Auth dashboard settings, Firebase console, Play Console, and backups are not readable from the repo or MCP → marked **UNVERIFIED**. Latest CI run status not checked (`gh` is not installed).
- Labels: **CONFIRMED** = reproduced or read directly from the running database/code; **STATIC** = read from code but not executed; **UNVERIFIED** = could not be checked.

---

## 9.1 Executive summary

**Couple isolation holds.** Every test of one couple reaching another couple's data failed, at the database: reading their messages (0 rows), reading their profiles (0 rows), writing into their chat (RLS rejected), moving a row into their couple (0 rows). Storage is private and scoped by couple folder; Realtime presence is gated by a membership function; Postgres change events go through the same RLS. Pairing and recovery codes are unbiased CSPRNG output with server-side throttling, and the 314-test pgTAP suite covers these boundaries. I found no path to another couple's data.

**The real risks are elsewhere:**

1. **Production is not running the schema in the repo.** Production has 7 database objects — chat/note/comment rate limiting, time-capsule sealing, a memory version counter, and photo cleanup on memory edit — that exist in no migration on any branch. CI and the pgTAP suite test a different database than production. A rebuild from the repo silently loses rate limiting and **unseals time capsules** (in the repo schema the capsule message is readable by the partner through the API from day one).
2. **Inside a couple, authorship is not enforced.** Either partner can insert chat messages as the other, edit the other's messages and moods, and delete them — CONFIRMED by SQL. The chat UI also offers "delete" on the partner's messages.
3. **Data loss paths:** concurrent comments on a memory overwrite each other (whole-row upsert, no concurrency check); photos are permanently unreadable if both partners lose their devices (the couple key has no backup); a failed chat send leaves a message that looks sent but never arrives.
4. **Account recovery and retention gaps:** there is no password reset at all; deleted couples' photos are queued for removal but the cleanup job is not scheduled in production; no privacy policy or data export exists for a store listing.
5. **No crash reporting or monitoring**, so none of the above would be visible once real couples use it.

**Can it safely hold real couples' private data?** For confidentiality between couples, yes, with good evidence. For integrity and durability of a couple's own data, and for operating it in production, not yet.

**Verdict: HIGH RISK** (§9.11). No critical cross-couple vulnerability, but several major issues must be closed before real users.

---

## 9.2 Production readiness scorecard

Scoring: 9–10 verified with tests and no material gaps; 7–8 sound with minor gaps; 5–6 works with real gaps; 3–4 significant defects; 1–2 missing or broken. An implementation existing earns nothing by itself.

| Category | Score /10 | Findings | Notes |
|---|---:|---:|---|
| Authentication | 5 | F-04, F-08, F-11 | Solid session wipe on every exit path; no password reset; leaked-password check off in prod |
| Authorization / couple isolation | 8 | F-01 | Cross-couple isolation verified by execution; intra-couple authorship unenforced |
| Cryptographic security | 7 | F-05, F-14 | Correct AES-GCM/X25519/HKDF, key pinning with change confirmation; no key backup; scope is photos only (not claimed otherwise) |
| Flutter architecture | 6 | F-16 | Enforced boundaries (architecture test); `CoupleSession` 2,087 lines |
| Riverpod / state management | 7 | — | Bridge now test-enforced; generation-based stale-result guards |
| Supabase backend | 4 | F-02, F-03, F-10 | Prod/repo drift; cleanup unscheduled; push function unthrottled |
| PostgreSQL / RLS | 7 | F-01, F-15 | RLS on all 21 tables, search_path pinned on definer functions; author columns unbound |
| Realtime | 7 | — | Multiplexed, couple-scoped, RLS-filtered; no gap detection after reconnect (STATIC) |
| Local persistence | 7 | — | Per-user cache keys, allowlist wipe, keys in secure storage, backups disabled |
| Offline synchronization | 4 | F-06, F-07, F-13 | Scrapbook has a queue; chat and memories do not; lost-update race |
| Notifications | 5 | F-09, F-10, F-11 | Server-side recipient resolution, allowlisted tap routes; content in previews |
| UI/UX | 7 | — | Two device E2E passes today; accessibility rules enforced in tests |
| Performance | 6 | — | Paging, isolate crypto, indexes matched to queries; unmeasured on low-end devices |
| Reliability | 4 | F-02, F-06, F-07 | Silent divergence paths |
| Testing | 7 | F-02 | 735 Flutter + 314 pgTAP + realtime E2E; tests the wrong schema relative to prod |
| Infrastructure | 4 | F-02, F-19 | Manual deploys of migrations and functions; signing guard is good |
| Observability | 1 | F-12 | No crash reporting, no monitoring |
| Privacy / data protection | 5 | F-03, F-09, F-20 | Encrypted photos, backup disabled; no policy, export, or working storage cleanup |

---

## Findings

### F-01 — Within a couple, authorship can be forged and the partner's content edited or deleted
- **Severity:** 🟠 Major · **Category:** Authorization / integrity · **Status:** CONFIRMED (executed)
- **Objects:** policies `Couple access to love_notes` and `Couple access to moods` (`FOR ALL USING is_member_of_couple(couple_id)`, no separate `WITH CHECK`); column grants on `love_notes` include `sender_id` for INSERT/UPDATE; no trigger binds `sender_id` / `moods.user_id` to `auth.uid()`. Same shape for `timeline_items.comments` (a JSON array any member can rewrite) and `topic_cards.liked_by_user_ids`.
- **Client:** `lib/features/chat/love_chat_controller.dart:425-432` sets `sender_id: sessionUserId` correctly, but nothing on the server requires it. `lib/features/chat/presentation/widgets/chat_message_list.dart:44-49,130` opens a delete sheet on long-press for **any** message, and `deleteMessage` (`love_chat_controller.dart:455-472`) deletes by id with no ownership check.
- **Evidence (as Alex, rolled back):**
  - `INSERT INTO love_notes (couple_id,type,content,sender_id) VALUES (<their couple>,'chat','FORGED by Alex as Jamie',<Jamie's id>)` → `INSERT 0 1`
  - `UPDATE love_notes SET content='EDITED by Alex' WHERE id = <one of Jamie's messages>` → `UPDATE 1`
- **Attack scenario:** a partner (or anyone holding that partner's session token) with a plain REST call puts words in the other partner's mouth, rewrites what they said, or erases messages, moods and comments. The other partner's app shows it as theirs. Privileges: a member of the same couple. Cross-couple: not possible (verified).
- **Impact:** in a relationship app, a forged or rewritten message is a trust and safety problem — and the history is unauditable. OWASP API1:2023 (object-level authorization) and MASVS-AUTH.
- **Reproduce:** sign in as partner A, `POST /rest/v1/love_notes` with `sender_id` = partner B; or `PATCH /rest/v1/love_notes?id=eq.<B's message>`.
- **Fix:** split the `FOR ALL` policies; bind authorship on write and restrict update/delete to the author:
  ```sql
  create policy "love_notes insert own" on public.love_notes for insert to authenticated
    with check (is_member_of_couple(couple_id) and sender_id = auth.uid());
  create policy "love_notes update own" on public.love_notes for update to authenticated
    using (is_member_of_couple(couple_id) and sender_id = auth.uid())
    with check (is_member_of_couple(couple_id) and sender_id = auth.uid());
  create policy "love_notes delete own" on public.love_notes for delete to authenticated
    using (is_member_of_couple(couple_id) and sender_id = auth.uid());
  -- same for moods.user_id; move comments to their own table with author_id
  ```
  Only offer "Delete" on your own messages in the UI. **Product decision needed:** may a partner delete the other's message or comment?
- **Verify:** a pgTAP test that a forged-sender insert, a partner-message update and a partner-message delete each fail; and that the author's own still succeed.
- **Status (2026-12-05): fixed, and applied to production** (recorded as version `20261205130000`; afterwards every fingerprint category matched a repo-built database exactly) (`20261205130000_authorship_and_deletion_requests.sql`, tested by `016_authorship.sql`; invariant S19). Product decision: only an item's author edits or deletes it.
  - Chat messages, note-its, moods and memory notes: author-only, with no way for the partner to delete them. Messages and moods bind `sender_id`/`user_id` to the caller. Memory notes are stamped with `authorId` by a trigger, which refuses removing or rewriting the partner's notes; pinning stays open.
  - Memories, bucket list items, calendar events, time capsules and custom topic cards gain `created_by`. Only the author edits content or deletes. The partner asks through `request_deletion`, and the author approves or declines in the new Deletion Requests screen (`resolve_deletion_request`). Shared actions stay open to both: ticking off, reordering, pinning, liking, opening a capsule.
  - Rows created before the migration have no recorded author and stay open to both partners, as do rows whose author deleted their account.
  - The app hides the actions it can no longer take. Memory notes now go through their RPCs instead of whole-row upserts.

### F-02 — Production runs database logic that is not in source control
- **Severity:** 🟠 Major (production blocker) · **Category:** Migrations / deployment · **Status:** CONFIRMED (prod read-only + repo search)
- **Evidence:** production and the repo both report 56 migrations, up to `20261205000000`, yet production has objects no migration creates, and `git log --all -S` finds none of them on any branch:
  - tables `write_rate_limits`, `time_capsule_messages`; column `timeline_items.version`;
  - functions/triggers `consume_write_quota`, `limit_love_note_writes` (chat 30/min, notes 12/min), `limit_memory_note_writes` (20/min), `seal_time_capsule_on_insert`, `guard_time_capsule_on_update`, `bump_timeline_item_version`, `enqueue_timeline_photo_cleanup`.
  A column-level diff of production against the repo-built database shows exactly these 7 objects and nothing in the other direction.
- **Impact:**
  - CI, pgTAP and the realtime E2E tests verify a schema production doesn't run.
  - Restoring or recreating the project from the repo silently drops rate limiting and time-capsule sealing. In the repo schema `time_capsules.message` is stored in plain sight, so a partner can read a sealed capsule through the API on the day it is written; the app's client-side lock is the only thing in the way.
  - Photos removed from a memory are only queued for deletion in production.
  - Whoever changes these next has no history, review or tests.
- **Fix:** `supabase db diff --linked` (or dump these definitions) into a new migration, add pgTAP tests for sealing and rate limits, then make CI fail on drift (e.g. a scheduled `supabase db diff --linked` job). Establish that the dashboard SQL editor is never used for schema changes.
- **Status (2026-12-05): fixed, and applied to production** (recorded as version `20261205120000`; afterwards every fingerprint category matched a repo-built database exactly). A full fingerprint comparison found more than listed above. Production also had six RPCs (`update_timeline_item`, `add_timeline_comment`, `delete_timeline_comment`, `toggle_timeline_comment_pin`, `set_timeline_positions`, `answer_daily_question`; none used by the app), five CHECK constraints, and a dashboard-made duplicate storage policy. In the other direction, production **lacked** `user_deletion_cleanup_trg`, so account deletion there didn't notify the partner or invalidate the recovery code. Production's `timeline_items_photo_urls_max` (`<= 2`) also rejects the 3-photo memories the app has allowed since `273b5fa`.
  - `20261205120000_capture_production_only_schema.sql` captures all of it, using production's own function bodies. The photo cap is set to 3, the deletion trigger is restored, and the duplicate policy is dropped.
  - After a `db reset`, the repo-built database matches production in every function (including grants), column, table grant, RLS flag, index, bucket and publication. The only differences are those four intended changes.
  - Tests: `supabase/tests/015_production_parity.sql` (37 tests), invariant S18.
  - Drift check: `.github/workflows/schema-drift.yml` (needs the `PROD_DB_URL` secret) with `supabase/scripts/schema_fingerprint.sql`.
- **Verify:** a fresh `supabase db reset` produces a schema whose `information_schema.columns` and trigger list equal production's.

### F-03 — Deleted couples' and accounts' photos are never removed in production
- **Severity:** 🟠 Major · **Category:** Privacy / retention · **Status:** CONFIRMED (prod: `pg_cron` not installed; queue currently empty)
- **Evidence:** deletes enqueue paths into `storage_cleanup_queue` (`enqueue_couple_storage_cleanup`, `enqueue_user_avatar_cleanup`, prod-only `enqueue_timeline_photo_cleanup`); only the `storage-cleanup` edge function drains it, and `docs/security/manual-actions.md:134-139` says it must be scheduled by hand. Production has no `pg_cron`, so it isn't scheduled. Edge-function listing timed out over MCP, so whether `storage-cleanup` is even deployed is UNVERIFIED.
- **Impact:** "delete account" leaves the person's photos in storage indefinitely. They are AES-GCM encrypted, which limits harm, but this is still a retention promise not kept (store account-deletion policies, GDPR erasure).
- **Fix:** enable Supabase Cron, schedule an hourly call with the service-role key from Vault, and add an alert if the queue's oldest row is over a day old.
- **Verify:** delete a test couple; within an hour its `couples/<id>/` prefixes are gone and the queue is empty.
- **Status (2026-12-06): fixed, and applied to production** (recorded as version `20261206090000`; afterwards every fingerprint category matched a repo-built database exactly). `storage-cleanup` had never been deployed, so it now is, with JWT verification off; it checks its own caller.
  - pg_cron calls `invoke_storage_cleanup()` at :17 past each hour. That function makes the call through pg_net only when the queue holds something.
  - The call authenticates with a random token kept in Vault. The function checks it through `storage_cleanup_token_valid()`, so neither that token nor the service-role key is copied anywhere.
  - An entry that has waited over a day logs a Postgres warning, which an alert can watch. Per environment, the function URL is the Vault secret `storage_cleanup_url`.
  - Verified: locally, an uploaded object was queued, removed by a cron-style run, and its entry settled. In production, calls with no token or a guessed token got 401. A run on an empty prefix returned 200 and settled.
  - The leftover folders of couple `babef35f-…`, deleted before the queue existed, were queued, and their 5 objects (2 note-its, 3 memory photos) were removed.

### F-04 — No password reset
- **Severity:** 🟠 Major · **Category:** Authentication · **Status:** CONFIRMED (STATIC)
- **Evidence:** `lib/core/network/auth_service.dart` offers `signUpWithEmail`, `signInWithEmail`, `signInWithIdToken` (Google), `signOut`, `deleteUserAccount` — nothing calls `resetPasswordForEmail` and no screen offers it. The relationship recovery code restores the couple, not the account.
- **Impact:** an email/password user who forgets their password loses access to the account, and with it the couple's history on that account.
- **Fix:** add a reset flow via `resetPasswordForEmail` with a deep link (the `daystogether://` scheme is already registered in `AndroidManifest.xml:48`), plus a production redirect-URL allowlist.
- **Verify:** an E2E flow from "Forgot password" through to signing in with the new password.
- **Status (2026-12-06): fixed in the app; two dashboard settings outstanding** (`manual-actions.md` §10).
  - "Forgot password?" on the sign-in form emails a link (`resetPasswordForEmail`, PKCE) to `daystogether://app/reset-password`. The scheme is now registered on iOS too.
  - Opening the link signs the user in with a recovery session. A new `needsNewPassword` session stage then holds them on the new-password screen until they set one; going back signs out.
  - Verified against the local stack through the real API and email: request, email, link, code exchange, new password set, new password signs in, old one refused. Also verified: a reused password is refused, the link only completes on the device that asked, and the link works once.
  - Production still needs `daystogether://app/reset-password` in its allowed redirect URLs, and custom SMTP. Supabase's built-in email only reaches the project team.

### F-05 — Photos become permanently unreadable if no device holds the couple key
- **Severity:** 🟠 Major (needs a product decision) · **Category:** Cryptography / data loss · **Status:** CONFIRMED (STATIC)
- **Evidence:** the couple photo key is generated once, on the creating device (`lib/core/session/couple_session.dart:1548`), and only ever leaves a device wrapped for the partner's public key (`couple_key_exchange.dart:335-362`). There is no backup or escrow. Uploads refuse to proceed without it (`encrypted_storage_service.dart:28-43`, by design).
- **Scenarios:** both partners change phones or reinstall without the other device present; or the creator reinstalls before the partner has joined. Every photo is then undecryptable, and new uploads stall on "Still syncing encryption keys".
- **What's done well:** keys sit in `FlutterSecureStorage` with no SharedPreferences fallback; logout keeps them (per user) and account deletion wipes them; partner public keys are pinned on first use, and a changed key needs explicit confirmation in the UI (`partner_key_security_card.dart`), which blocks a server-side key swap.
- **Fix options:** a user-held recovery secret that wraps the couple key (e.g. derived from the existing recovery code with Argon2id), or a clear in-app warning that photos depend on keeping at least one device. Choosing between them is a product decision.
- **Decision (2026-12-06):** back the photo key up under the recovery code.
- **Status (2026-12-06): fixed, and applied to production** (recorded as version `20261206160000`). Afterwards every fingerprint category matched a repo-built database exactly. The security advisor lists only the expected items: the new table has RLS with no policies (no client access, like the other service-role tables), and the two RPCs are on the allowlist.
  - **Backup:** `CoupleKeyBackup` (`lib/core/security/couple_key_backup.dart`) seals the couple key under the recovery code's 16-character secret half, about 83 bits. It uses Argon2id (19 MiB, 2 passes), then AES-256-GCM bound to the couple id. The lookup half, which the server stores in the clear, is not part of the key.
  - **Server:** `20261206160000_couple_key_backup.sql` adds the service-role-only `couple_key_backups` table and two member-only RPCs. A store is accepted only for the couple's current code. A trigger deletes the backup whenever the code changes or is cleared (regeneration, unlink, account deletion). Invariant S22.
  - **App:** a backup is made when a recovery code is created or regenerated. After recovering with the code, the key is restored automatically. A signed-in partner on a new phone (the audit's main scenario, which needs no recovery) unlocks the key by entering the code on the relationship profile, which also shows whether the key is backed up. An existing key on a device is never replaced.
  - **Existing couples** have no backup until one of them gets a new recovery code, because the app never stored the old code. The profile card tells them to.
  - **Follow-up (2026-12-06): the server never sees the secret. Applied to production** (recorded as version `20261206170000`; every fingerprint category then matched a repo-built database exactly, and the 2 existing couples kept their codes as scheme 1). The server used to generate each recovery code and receive it again at every recovery, so it saw the value the backup is sealed under. Now the app makes the 16-character secret (`RecoverySecret`) and sends only `SHA-256('days-together/recovery-verifier/v1|' + secret)`, which the server bcrypts. Recovery sends the lookup half and that verifier (`20261206170000_client_held_recovery_secret.sql`, invariant S23).
    - **Old codes and old app versions keep working.** Codes made before this change (`recovery_code_scheme = 1`) are checked whole: the server answers `FULL_CODE_REQUIRED`, which is not counted as a failed attempt, and the app retries with the full code. The server made those codes, so this exposes nothing new. Getting a new recovery code replaces them.
    - **Order:** apply the migration before releasing an app built with this change. That app sends the new parameter, which an older database rejects.
    - **Tests:** `supabase/tests/023_client_held_recovery_secret.sql` (18), `test/recovery_secret_test.dart` (5) and 6 more in `test/pairing_service_test.dart`.
  - **Tests:** `supabase/tests/022_couple_key_backup.sql` (16), `test/couple_key_backup_test.dart` (11), 10 more in `test/pairing_service_test.dart`, and `test/photo_key_backup_card_test.dart` (4).

### F-06 — Concurrent edits to a memory overwrite each other (lost update)
- **Severity:** 🟠 Major · **Category:** Synchronization / data loss · **Status:** STATIC (not reproduced on devices)
- **Evidence:** `addCommentToItem` copies the locally held comment list, appends, and upserts the **whole row** including every field (`timeline_controller.dart:785-817`). Comments live as one JSON array on the row. There is no version check: production bumps `timeline_items.version` (F-02), but the client never reads or sends it (`grep "version"` in `lib/features/timeline` finds nothing).
- **Scenario:** both partners comment on the same memory within the same realtime round trip, or one comments from a stale (offline) copy. The later write replaces the array and erases the other's comment; the same happens to title, description and photos.
- **Fix:** move comments to their own table (one row per comment, with an author column — this also closes F-01 for comments); for the memory row, update only changed columns, guarded by `version` (`.eq('version', expected)`), and re-fetch on conflict.
- **Verify:** an integration test with two clients commenting concurrently ends with both comments present.
- **Status (2026-12-06): fixed in the app** (no schema change: the version counter and `update_timeline_item` were already in production, captured by F-02).
  - **Notes.** Since F-01 they go through `add_timeline_comment` / `delete_timeline_comment` / `toggle_timeline_comment_pin`, which change one note server-side. The memory save no longer sends the notes array at all.
  - **Content.** It is saved through `update_timeline_item` with the version the edit started from. A stale save is refused (`conflict`). The app then re-fetches the memory, shows the newer version, and says the edit wasn't saved. A failed save keeps the edit dialog open instead of faking success locally.
  - **Pin.** It is written on its own and isn't part of the version, so the partner pinning never makes an edit stale, and an edit never puts back an old pin.
  - **Photos.** Ones an edit dropped are removed only after it is saved (they used to be removed before the write). New uploads are removed again if the save is refused.
  - **Verified.** `test/e2e/memory_concurrency_e2e_test.dart` runs against the real server and now runs in CI. Two clients wrote 20 notes at once and all 20 survived, each stamped with its real author. A stale save got a conflict and left the newer title. The partner's pin neither blocked the author's edit nor was undone by it. The partner couldn't save over the author's content.

### F-07 — Chat has no outbox; a failed send looks sent
- **Severity:** 🟡 Moderate · **Category:** Offline / reliability · **Status:** STATIC
- **Evidence:** `sendMessage` writes the message to local state and cache first, then upserts (`love_chat_controller.dart:410-453`). On failure the screen shows a snackbar (`love_chat_screen.dart:53-58`), but the message stays in the list as if sent, with no failed state and no retry. `deleteMessage` deletes locally and swallows a server error (`:455-472`), so a delete can silently not happen.
- **Impact:** a partner never receives a message the sender believes they sent; the two devices' histories diverge until a reload.
- **Fix:** a pending/failed status per message, with an outbox retried on reconnect. The upsert is already idempotent by client-generated id, so retries are safe.
- **Status (2026-12-06): fixed in the app** (no server change).
  - **Status per message.** Each chat message is `sent`, `sending` or `failed` (`ChatSendStatus`). Your own message shows "Sending…" until the server has it, and "Not sent · Tap to retry" if it didn't get there.
  - **Outbox.** Unsent messages are kept in memory and in the cache. The cap never trims them, and one cached mid-send reads back as not sent. After every (re)sync (launch, pairing, reconnect) they are sent oldest first, stopping at the first failure. A tap retries one.
  - **Idempotent.** A message is never sent twice at once, and a retry reuses the message's id and original time, so repeats are harmless. The partner push goes only after the server has the message.
  - **Delete.** A delete that the server didn't take puts the message back and says so. Deleting a message that never arrived just drops it locally.
  - **Tests.** `test/chat_outbox_test.dart` has 15 tests.
  - **Residual:** the order of messages still follows the sender's clock (F-13).

### F-08 — Auth hardening settings
- **Severity:** 🟡 Moderate · **Status:** partly CONFIRMED
- **Evidence:** the production advisor reports **leaked password protection disabled** (CONFIRMED). The repo's `supabase/config.toml` uses CLI defaults (`minimum_password_length = 6`, `enable_confirmations = false`, `secure_password_change = false`); the production values for these live in the dashboard and are UNVERIFIED.
- **Fix:** enable leaked-password protection; a minimum length of 8 or more; email confirmation; secure password change. Record the intended production auth settings in the repo.
- **Status (2026-12-06): fixed in the repo; the dashboard settings are a manual step.**
  - **Recorded.** The intended production auth settings are in `docs/security/manual-actions.md` §13: length 8, leaked-password protection, email confirmation, secure password change, and secure email change. No migration or MCP tool can set them.
  - **Local config.** `supabase/config.toml` now uses `minimum_password_length = 8` and `secure_password_change = true`. Email confirmation stays off locally only so e2e sign-ups get a session; that is documented in the file.
  - **App.**
    - Signing up and resetting a password require 8+ characters (`password_policy.dart`). Signing in does not, so accounts with older 6-character passwords keep working.
    - `authErrorMessage` names a breached password (`weak_password` with reason `pwned`) and a change that needs a recent sign-in (`reauthentication_needed`).
  - **Verified.**
    - `test/password_policy_test.dart` (6).
    - The local auth server, restarted with the new config, refuses a 7-character sign-up with `weak_password` (reason `length`).
    - pgTAP 440, e2e 10 and the full Flutter suite (1019) pass.

### F-09 — Notification previews carry private content
- **Severity:** 🟡 Moderate · **Status:** CONFIRMED (STATIC)
- **Evidence:** chat deliberately sends a generic body (`love_chat_controller.dart:441-442`), but other features send content: memory comments `'$authorName commented: "$content"'` (`timeline_controller.dart:1291`), memory titles (`:823`), calendar event titles (`calendar_controller.dart:205,251`), bucket list titles (`bucket_list_controller.dart:215`), custom topic card text (`topic_cards_controller.dart:399`). No `visibility`/`publicVersion` is set, so these show on the lock screen by default and pass through Google's FCM servers.
- **Fix:** apply the chat rule everywhere — a generic body, with content loaded after the tap — or let users opt in to previews.
- **Status (2026-12-06): fixed in the app.**
  - **Catalog.** `sendPartnerNotification` now takes only a `PartnerNotice` (`lib/core/notifications/partner_notice.dart`), an enum of constant title/body/feature texts. A call site has nowhere to put a title, note, message, question or date. The six content-bearing notifications now say only what happened.
  - **Routing.** Note-it notifications (`love_notes`) also open the notes screen now; before, tapping one went nowhere.
  - **Tests.** `test/partner_notice_test.dart` checks that every notice has text without quotes, routes to a screen, and that no call site builds its own text.
  - **Policy.** The privacy policy now promises no content in notifications.
  - **Residual:**
    - Installed builds older than this one still send previews until updated.
    - The `send-push-notification` function still relays whatever text a client sends. Having it look up the text by notice name would also cover old and modified clients; that ties into F-10.

### F-10 — The push function has no rate or size limits
- **Severity:** 🟡 Moderate · **Status:** CONFIRMED (STATIC)
- **Evidence:** `supabase/functions/send-push-notification/index.ts` authenticates the caller and derives the sender and recipient on the server (good), but passes client `title`, `body` and `data` through unbounded, with no per-user rate limit.
- **Impact:** a partner or a stolen token can flood the other partner with arbitrary text; the cost scales with calls.
- **Fix:** cap the lengths, and reuse `consume_write_quota` (once it's in the repo, F-02) at e.g. 30 per minute per user.
- **Status (2026-12-06): fixed and live in production.** Migration `20261206120000` is applied and recorded, and `send-push-notification` v6 is deployed with `verify_jwt` still on. The production schema fingerprint matches the repo in all ten categories.
  - **Size.** Requests over 4 KB are refused (413) before parsing.
  - **Text.** The function picks the text itself from `notices.ts`, mirroring the app's `PartnerNotice`; a Dart test keeps the two equal. It ignores the request's title, body and `data`. An unknown notice or feature is refused (400), and `item_id` must be a short id. Older builds still get a notification, with their feature's generic text, so this also closes the F-09 residual: no client, old or modified, can put text on the partner's lock screen.
  - **Rate limit.** Each sender gets at most 30 a minute, and the 31st gets 429 with `Retry-After`. This uses a new `consume_write_quota_for(user, …)` that only the service role can call. `consume_write_quota` itself counts against `auth.uid()`, which is null under the function's service role, so it would never limit anything there.
  - **Verified.** pgTAP `018_push_rate_limit.sql` (9) and Node `notices.test.mjs` (5) pass. Against the served function with two real users:
    - Oversized, unknown, free-text, bad-id and forged-sender requests are refused.
    - 30 sends pass, mixing new and old request shapes; the 31st gets 429 with `Retry-After`.
    - The partner's own quota is untouched.

### F-11 — The push token survives a server-side sign-out
- **Severity:** 🟡 Moderate · **Status:** CONFIRMED (STATIC)
- **Evidence:** `logout()` unregisters the token (`couple_session.dart:2014-2015`), but the revoked/expired-session branch cannot (`:630-637`, as its comment notes). The token stays registered to the old user until another account registers on that device.
- **Impact:** after a remote sign-out, a phone still receives the partner's notifications, including content previews (F-09).
- **Fix:** delete tokens server-side when sessions are revoked, or have the function drop tokens whose user has no live session; on the device, call `FirebaseMessaging.deleteToken()` in the signed-out branch.
- **Status (2026-12-06): fixed; server half live in production.** Migration `20261206140000` is applied and recorded, `send-push-notification` v7 is deployed with `verify_jwt` on, and the schema fingerprint matches the repo in all ten categories. The device half (`forgetDevice`) ships with the next app build.
  - **On the device.** The signed-out branch calls `forgetDevice()`, which runs `FirebaseMessaging.deleteToken()` and needs no session. Pushes to the old token stop arriving, and FCM's UNREGISTERED makes the function prune the row. After a normal logout it runs too, but only after the row is deleted.
  - **On the server.** Before sending, `send-push-notification` calls `prune_push_tokens_if_signed_out(partner)` (service role only). If the partner has no live `auth.sessions` row (revoked, or past `not_after`), their tokens are deleted and nothing is sent. This also covers a phone that never opens again.
  - **Verified.**
    - pgTAP `020_push_requires_live_session.sql` (9).
    - `account_isolation_test.dart`: the revoked-session test now requires the token to be invalidated.
    - Against the served function with real users: B registers a token and signs out everywhere; A's next notification is skipped and B's token row is deleted.

### F-12 — No crash reporting or monitoring
- **Severity:** 🟠 Major (operations) · **Status:** CONFIRMED
- **Evidence:** `pubspec.yaml` has no Crashlytics, Sentry or equivalent; errors go to `debugPrint` (210 call sites), which only reaches logcat.
- **Fix:** Firebase Crashlytics (Firebase is already integrated) with PII scrubbing, plus Supabase log alerts for the edge functions.
- **Status (2026-12-06): fixed in the app (Android); console setup outstanding** (`manual-actions.md` §11).
  - Release builds send uncaught Flutter and async errors to Crashlytics through `CrashReporter`, which starts first at launch. Debug builds send nothing.
  - **Scrubbing.** Every report goes through `scrubReportText`, which removes emails, JWTs and bearer tokens, URL query values (signed Storage URLs) and ids. It is sent as its type plus that text, never the original object. A `FormatException`'s quoted input is dropped, and messages are capped at 500 characters.
  - **No identity.** Reports carry no user identifier and no custom keys.
  - The Crashlytics Gradle plugin (3.0.8) is applied on Android.
  - **Outstanding:**
    - iOS has no Firebase configuration, so no push or crash reports there.
    - Crashlytics alerts and Supabase log alerts for the edge functions are dashboard settings.

### F-13 — Chat order depends on the sender's device clock
- **Severity:** 🟡 Moderate · **Status:** STATIC
- **Evidence:** `created_at` comes from the client (`love_chat_controller.dart:431`) and drives the order and the paging cursor. The earlier E2E run saw "JWT issued at future" from emulator clock skew.
- **Fix:** let the column default `now()` decide, or override it in a trigger.
- **Status (2026-12-06): fixed and live in production.** Migration `20261206130000` is applied and recorded, and the production schema fingerprint matches the repo in all ten categories.
  - **Trigger.** `stamp_love_note_time` sets `love_notes.created_at` to the server's `now()` on every insert, whatever the client sends (older builds still send their own), and keeps it unchanged on update. That covers chat and note-its.
  - **Outbox retries.** A retry is an upsert of the same id, so a retried message keeps the time it first reached the server.
  - **App.** The chat no longer sends `created_at`; it takes the stored time from the write's response and re-sorts, so the bubble and the order follow the server.
  - **Tests.**
    - pgTAP `019_love_note_server_time.sql` (6): clocks ahead and behind are replaced, updates and upserts can't move the time.
    - `chat_outbox_test.dart`: the server's time decides the order, even for a message written earlier that arrived later.
    - The live paging e2e now seeds by real server times, and checks that a claimed 2023 time is ignored.

### F-14 — Decryption silently falls back to plaintext
- **Severity:** 🔵 Minor · **Status:** CONFIRMED (STATIC)
- **Evidence:** `PhotoEncryptionService.tryDecryptBytes` returns the input unchanged when decryption fails (`photo_encryption_service.dart:52-61`), to support legacy unencrypted photos.
- **Impact:** anyone able to write to the couple's storage folder (the partner, or the service role) can make an unauthenticated image display as if it were genuine.
- **Fix:** once legacy photos are migrated, require a valid AES-GCM tag, or use a magic header to tell the two apart.
- **Status (2026-12-06): fixed in the app** (invariant S21).
  - **Production check (read-only).** No legacy photos to migrate: storage holds only three 0-byte `.emptyFolderPlaceholder` objects.
  - **Change.** Display goes through `PhotoEncryptionService.decryptForDisplay`, which returns bytes only for a valid AES-GCM box under the couple key, and null otherwise (no key yet, unencrypted, altered, or another key). `StorageImageBuilder` no longer shows bytes that merely look like an image. `tryDecryptBytes` and the image-header check are removed.
  - **Verified.** `test/photo_encryption_service_test.dart` covers all four refusals plus a valid photo, and checks that no fallback remains. The full suite (1027) passes.

### F-15 — Default grants broader than needed
- **Severity:** 🔵 Minor · **Status:** CONFIRMED
- **Evidence:** `authenticated` holds `TRUNCATE`, `TRIGGER` and `REFERENCES` on every public table (the Supabase default). PostgREST exposes no TRUNCATE, so it isn't reachable today. The production advisor flags mutable `search_path` on `handle_updated_at` and `update_updated_at_column` (invoker functions, low risk).
- **Fix:** `revoke truncate, trigger, references on all tables in schema public from anon, authenticated;` and set `search_path` on the two functions.
- **Status (2026-12-06): fixed and applied to production.** Migration `20261206150000` is recorded (63 in all), no extra grants remain, and the schema fingerprint matches the repo in all ten categories. The advisor no longer reports `function_search_path_mutable`.
  - `anon` and `authenticated` lose TRUNCATE, REFERENCES, TRIGGER and MAINTAIN on every public table, and on tables later migrations create (default privileges for `postgres`). SELECT/INSERT/UPDATE/DELETE, which RLS governs, are unchanged.
  - `handle_updated_at` and `update_updated_at_column` now have `search_path = ''`.
  - **Verified.** pgTAP `021_narrow_default_grants.sql` (7) passes, and so do the full suite after `supabase db reset` (447), e2e (10) and Flutter.

### F-16 — `CoupleSession` is a 2,087-line god class
- **Severity:** 🟡 Moderate (maintainability) · **Status:** CONFIRMED
- **Evidence:** `lib/core/session/couple_session.dart` holds auth state, both profiles, pairing and recovery, key exchange, avatar upload, presence, the activity log and notifications. The next largest files are `timeline_controller.dart` (1,339) and `noteit_screen.dart` (1,007).
- **Note:** its lifecycle is careful — every identity exit wipes data, there's a stale-result guard, and the bridge is now test-enforced (`4ab2127`). The risk is in changing it, not in how it behaves today.
- **Fix:** extract pairing/recovery and the avatar/profile writes into services behind the existing interface, one at a time, each step under the current tests.
- **Status (2026-12-06): both planned steps are done.** Step 1 moved pairing and recovery out; step 2 moved the profile, avatar and couple-detail writes out.
- **Step 1, pairing and recovery:**
  - `PairingService` (`lib/core/session/pairing_service.dart`) now holds the work: minting and storing the couple key, the five pairing RPCs, reading the joined couple, and the error messages. It has no state and reaches Supabase only through `CoupleService`, which gained `fetchCouple`.
  - `CoupleSession` keeps its public methods unchanged. They now only apply the results to its fields and preferences. The file is 1,999 lines, down from 2,115.
  - **Newly tested.** A successful or refused join could not be tested before, because it sat behind the session's private `_userId`. `test/pairing_service_test.dart` (12 tests) now covers it, along with create, recover (including the lockout message), code refresh and the session's `applyJoinedCouple`.
- **Step 2, profile writes:**
  - `ProfileWriter` (`lib/core/session/profile_writer.dart`) now does the writes: names, current activity, the couple's title and start date and time, avatar upload and publishing, and the partner notice. Like `PairingService`, it has no state and reaches Supabase only through `ProfileService` and `CoupleService`, which gained `updateCouple`. `CoupleSession` accepts an injected `ProfileService` for tests.
  - **One behavior change:** saving the title, date or time ran in the background with no error handler, so a failure became an unhandled error and was reported as a crash. Now it is logged like every other best-effort save. The local value is kept either way.
  - **Tested:** `test/profile_writer_test.dart` (11 tests).
  - `couple_session.dart` is 1,929 lines, down from 2,115 before step 1.
- **What remains in `CoupleSession`:** auth state, the `users` and `couples` streams, and onboarding. Those are its actual job. Splitting them is not planned.

### F-17 — Release logging
- **Severity:** 🔵 Minor · **Status:** CONFIRMED (STATIC)
- **Evidence:** `debugPrint` is not stripped in release builds. No token, key or message content was found being logged; errors can include server messages.
- **Fix:** route through a logger that is silent in release and forwards to crash reporting (F-12).
- **Status (2026-12-06): fixed in the app.**
  - `main()` first calls `silenceDebugPrintInRelease()` (`lib/core/errors/release_logging.dart`), which makes `debugPrint` a no-op in release builds. All 225 log calls go through it, so nothing reaches the device log. Debug and profile builds log as before.
  - Errors still reach Crashlytics, scrubbed, through `CrashReporter` (F-12). Log lines are deliberately not forwarded as breadcrumbs, so a report carries only the error.
  - **Verified.** `test/release_logging_test.dart` (4) checks that release is silent, that `main()` silences first, and that `lib/` has no bare print call or `dart:developer` import.

### F-18 — Deployment is manual and CI does not cover release
- **Severity:** 🟡 Moderate · **Status:** CONFIRMED
- **Evidence:** `.github/workflows/ci.yml` runs format, analyze, tests, pgTAP and realtime E2E (good), but has no release build, no migration or function deployment, and no dependency vulnerability scan. Migrations and functions go out by hand (`docs/security/manual-actions.md`), which is how F-02 and F-03 happened.
- **Fix:** a deploy workflow (`supabase db push`, `supabase functions deploy`) gated on CI; `flutter build appbundle` in CI; Dependabot or OSV scanning.
- **Status (2026-12-06): CI half done; the deploy workflow is still open.**
  - **CI was not checking the app.** It pinned Flutter 3.38.1, but `pubspec.lock` needs 3.44 or newer, so `flutter pub get` failed. Format, analyze, the Dart tests, pgTAP and e2e had not run on recent pushes; only the edge-function tests passed. CI now uses 3.50.1, the version every local run was verified with.
  - **Release build.** The new `android-release` job runs `flutter build appbundle --release`. It is debug-signed via `ALLOW_DEBUG_SIGNED_RELEASE`, because CI holds no upload key, and the bundle is not kept. It needs no secrets, thanks to the `AppConfig` fallbacks. Locally the bundle built; only the symbol-strip step needs the Android `cmdline-tools`, which GitHub's runners have.
  - **Dependency scan.** The new `dependencies` job runs OSV-Scanner v2.7.1 on `pubspec.lock` and `package-lock.json`, and fails on any known vulnerability. A check of both lockfiles against the OSV database on 2026-12-06 found none (208 pub packages, 2 npm). `.github/dependabot.yml` proposes updates for pub, Gradle, GitHub Actions and npm.
  - **Still open.** A deploy workflow for migrations and functions. It needs production secrets and decides who can change production, so it waits for the owner.

### F-19 — Store-release requirements
- **Severity:** 🟠 Major (for a store release) · **Status:** CONFIRMED
- **Evidence:** no privacy policy or data-retention document in the repo or app; no data export. In-app account deletion exists. Google Play requires a privacy policy for an app handling personal data and photos.
- **Fix:** a privacy policy covering what is encrypted (photos only) and what isn't (chat, memories, moods, profile details are readable by the operator), retention, and deletion; linked in the app and the store listing.
- **Status (2026-12-06): policy written and linked in the app; publishing and store steps outstanding** (`manual-actions.md` §12).
  - **Policy.** `legal/privacy-policy.html` says plainly that only photos are end-to-end encrypted and that everything else is readable by the operator. It names every outside service (Supabase, FCM, Crashlytics, Google Sign-In, Google Fonts), and that some notifications carry a short preview (F-09). It gives retention as it actually works: account deletion is immediate, shared items stay with the partner, the whole shared space is deleted when the last partner leaves, and photos are removed by the hourly job. It also covers rights, children and a contact address.
  - **Links.** It is linked on the sign-in/sign-up screen (before any account exists) and in Settings, at `AppConfig.privacyPolicyUrl` (GitHub Pages).
  - **Tests.** `test/privacy_policy_test.dart` checks both links and that the key statements stay in the text.
  - **Not done:** a data export (on request by email, per the policy).

### Encryption scope (not a finding — documented for accuracy)
Only **photos** are end-to-end encrypted (avatars, memory photos, scrapbook images). Chat text, memory titles, descriptions and comments, moods, notes, profile details (phone, address, blood type, conditions), calendar events and time capsules are plaintext in Postgres and readable by anyone with the service role or database access. The app makes no broader claim — I found no "end-to-end" wording in UI strings or the README — but the privacy policy (F-19) must say this plainly.

---

## Section 3 — special investigations

### A. `CoupleSession` and the session lifecycle
- Every identity exit wipes local data: explicit `logout()` (`couple_session.dart:2014-2031`); server revocation or expiry, i.e. the signed-out branch (`:630-643`); and a different account appearing without a sign-out (`:645-656`). All three also reset Realtime (`RealtimeSubscriptionManager.instance.reset()`, `:624`) and cancel subscriptions.
- Controllers drop stale async results using `sessionGeneration` / `isStale`.
- Every couple-scoped controller is wired into the bridge, and that is now enforced by `test/architecture_test.dart` (commit `4ab2127`).
- **Residual issues:** F-11 (push token after revocation) and F-16 (size).

### B. Chat sender integrity (UI → state → repository → Supabase → Postgres)
- **UI:** `love_chat_screen.dart:51` calls `sendMessage(text, senderName)`; no sender id comes from the UI.
- **Controller:** sets `sender_id: sessionUserId`, taken from the session (`love_chat_controller.dart:430`). Correct.
- **Supabase/Postgres:** only `is_member_of_couple(couple_id)` is checked. **The chain breaks here (F-01).** The push function, by contrast, rejects a client-claimed sender (`index.ts:43-52`).

### C. Access-control matrix (verified at the database unless marked)

| Actor | Own couple's data | Other couple's data | Partner's own rows | Storage | Realtime |
|---|---|---|---|---|---|
| Unauthenticated (anon) | ✗ — `is_member_of_couple` returns false when `auth.uid()` is null; no anon grants on couples | ✗ | ✗ | ✗ (authenticated-only policies) | ✗ |
| Signed in, no couple | ✗ — reads own `users` row only | ✗ | — | ✗ (folder check against a null couple id) | ✗ |
| Partner A / B | read + write | ✗ **verified** | ✏️ can forge / edit / delete (**F-01**) | read/write the couple folder | own couple's topics only |
| Member of another couple | — | ✗ **verified** | — | ✗ (folder bound to own `couple_id`) | ✗ |
| Removed / unlinked member | ✗ — `users.couple_id` cleared, `protect_users_couple_id` blocks re-adding; wrapped keys removed by trigger | ✗ | — | ✗ | ✗ |
| Deleted account | rows cascade; empty couple deleted; photos queued (**F-03**: never drained) | — | — | queued only | — |
| Service role | everything (by design); sees all plaintext except photos | everything | — | everything (encrypted bytes) | — |

### D. Encryption architecture
- **Device identity:** an X25519 keypair per user per device, in `FlutterSecureStorage`. The public key is published in `users.public_key`.
- **Couple key:** a random AES-256 key, generated by the creator (`couple_session.dart:1548`). It's wrapped for the partner using X25519 then HKDF-SHA256 (with a domain-separation `info`) then AES-GCM, stored through `store_wrapped_key`, which checks both users are in the same couple, and readable only by its recipient (RLS).
- **Photos:** AES-256-GCM with a random 96-bit nonce per photo, encrypted in an isolate for large files.
- **Trust:** the partner's public key is pinned on first use; a change is withheld until the user confirms it in the profile screen.
- **Rotation:** none. A former partner keeps the old couple key but loses storage access through RLS.
- **Recovery:** none (F-05). A lost device needs the partner's device online to re-wrap.

### E. Local data isolation
- `SessionDataWiper` is an allowlist. Everything in SharedPreferences except the device-scoped keys is removed at the account level; the couple scope is removed on unlink. It also clears the SQLite activity log, the decrypted image caches and signed URLs (`session_data_wiper.dart:106-145`).
- Feature caches are keyed per user (`ScopedJsonCache`, enforced by the architecture test). Private keys are per user in secure storage, so another account on the same phone cannot use them.
- Android backup and device-transfer are disabled (`AndroidManifest.xml:14-22` plus `data_extraction_rules.xml`).
- **Not addressed:** no screenshot protection (`FLAG_SECURE`), which is a product choice; SQLite is not encrypted (it holds only the activity log, which is wiped on exit).

---

## 9.3 Critical and major security findings
No critical findings. Major: **F-01** (intra-couple forgery), **F-02** (unversioned production security logic: rate limits, capsule sealing), **F-03** (retention/erasure), **F-04** (account recovery). Moderate security: F-08, F-09, F-10, F-11. The brief's priorities: cross-couple access, auth bypass, private-key exposure, unauthorized media access and realtime leakage were each tested and **not found**; chat impersonation was found (F-01, within a couple only).

## 9.4 Data integrity and synchronization

| Risk | Where | Effect | Finding |
|---|---|---|---|
| Lost update | memory comments and fields | the partner's comment or edit is erased | F-06 |
| Silent send failure | chat | the message never arrives; the sender's history diverges | F-07 |
| Silent delete failure | chat | the delete never reaches the server | F-07 |
| Clock-driven order | chat | out-of-order messages under device clock skew | F-13 |
| Missed realtime events after reconnect | all streams | the manager resets and re-subscribes; whether rows changed in the gap are re-fetched depends on each controller's `syncInitialData` (STATIC, not tested end-to-end) | — |
| Offline queue | scrapbook only (`noteit_sync_manager.dart`, with backoff) | other features write only while online | F-07 |
| Key loss | photos | permanent | F-05 |

## 9.5 Technical debt matrix

| Priority | Component | Debt | Impact | Effort | Action |
|---|---|---|---|---|---|
| 1 | Supabase schema | production-only objects (F-02) | tests and restores don't match production | S | dump into a migration plus a drift check |
| 2 | RLS | `FOR ALL` policies without author binding (F-01) | integrity | S | split policies per command |
| 3 | Timeline | comments as a JSON array plus whole-row upsert (F-06) | data loss | M | a comments table and version-guarded updates |
| 4 | Chat | no outbox (F-07) | lost messages | M | pending/failed state and retry |
| 5 | Ops | manual deploys, no monitoring (F-12, F-18) | invisible failures | M | deploy workflow and Crashlytics |
| 6 | Session | `CoupleSession` size (F-16) | risky to change | L | gradual extraction |

## 9.6 Scalability (theoretical — no load tests run)
Assumptions: about 20 chat messages per active couple per day, a 2 MB average encrypted photo and about 30 photos per couple per year. Every active device opens about 15 Realtime channels: the manager multiplexes per table and couple, but each table is still its own channel.

| Scale | Expected behaviour | Likely bottlenecks | Required improvements |
|---|---|---|---|
| 100 couples | comfortably within the Free/Pro tier | none | F-02/F-03 first |
| 1,000 couples | ~2k devices × ~15 channels ≈ 30k channels at peak; ~60 GB/year of photos | Realtime concurrent connections and channels (plan limits); storage cost | one Realtime channel per couple listening to several tables; image downscaling before encryption |
| 10,000 couples | ~600 GB/year of photos; push ~200k/day | Realtime quota; Storage egress for signed URLs; the edge function is called per event | batch or coalesce notifications; CDN-cached ciphertext |
| 100,000 couples | Postgres write rate ~25/s average, with peaks higher; RLS function calls per row | `is_member_of_couple` (SECURITY DEFINER, per row) on large scans; `love_notes` size | keep the RLS subqueries `(select …)`-wrapped; partition or archive `love_notes`; read replicas |
| 1,000,000 couples | beyond a single Supabase project's comfortable Realtime limits | Realtime fan-out; storage at petabyte scale | sharding by couple, a dedicated realtime layer, lifecycle policies on storage |

The per-couple data volume is small; the costs that grow with couples are Realtime connections and photo storage.

## 9.7 Missing production systems

| System | Status | Priority | Reason | Recommendation |
|---|---|---|---|---|
| Crash reporting | Missing | Required | defects are invisible | Crashlytics |
| Backend monitoring and alerts | Missing | Required | cleanup and push failures are silent | Supabase log alerts; a check on the queue's age |
| Storage cleanup schedule | Implemented but not deployed (prod) | Required | erasure | Supabase Cron |
| Schema drift detection | Missing | Required | F-02 | a scheduled `db diff --linked` |
| Rate limiting | In production only, not in repo | Required | abuse and cost | commit it (F-02); extend to the push function |
| Password recovery | Missing | Required | lockout | F-04 |
| Account deletion | Implemented (DB and keys); storage part insufficient | Required | store policy | F-03 |
| Privacy policy / retention | Missing | Required (store) | legal | F-19 |
| Data export | Missing | Recommended | GDPR portability, user trust | JSON export of the couple's rows |
| Automated backups / restore test | UNVERIFIED (plan dependent) | Required | durability | confirm PITR is on; one restore drill |
| Release automation | Partial (CI checks only) | Recommended | repeatability | a deploy workflow |
| Dependency scanning | Missing | Recommended | supply chain | Dependabot/OSV |
| Encryption key recovery | Missing | Product decision | F-05 | decide, then build |
| Feature flags | Missing | Unnecessary now | — | — |
| Audit trail | Missing | Recommended after F-01 | disputes over edits | `updated_at`/`edited` markers on messages |
| Session revocation UI | Missing | Recommended | lost phone | "sign out other devices" (`signOut(scope: global)`) |

## 9.8 Top 20 fixes by ROI
1. Commit production-only database logic as a migration and add a drift check (F-02)
2. Bind authorship in RLS for `love_notes` and `moods`; restrict update/delete to the author (F-01)
3. Schedule `storage-cleanup` and confirm it is deployed (F-03)
4. Add crash reporting (F-12)
5. Password reset flow (F-04)
6. Enable leaked-password protection, set a stronger minimum length and email confirmation (F-08)
7. Comments table with an author column, plus version-guarded memory updates (F-06)
8. Chat pending/failed state and retry outbox (F-07)
9. Offer delete only on your own messages (F-01 UI)
10. Generic notification bodies everywhere (F-09)
11. Limits and a rate limit on `send-push-notification` (F-10)
12. Privacy policy describing encryption scope and retention (F-19)
13. Decide on, then implement, couple-key recovery or a warning (F-05)
14. Remove the push token on server-side sign-out (F-11)
15. Server-assigned `created_at` for chat (F-13)
16. Deploy workflow for migrations and functions (F-18)
17. pgTAP tests for authorship, capsule sealing and rate limits
18. Revoke TRUNCATE/TRIGGER/REFERENCES; pin `search_path` on the two functions (F-15)
19. Release logger (F-17)
20. Begin extracting `CoupleSession` (F-16)

## 9.9 Production blockers (7 — not padded to 10)
1. F-02 production schema not in source control
2. F-01 message and mood authorship forgeable
3. F-03 deleted users' photos never removed in production
4. F-04 no password reset
5. F-06 concurrent memory edits lose data
6. F-12 no crash reporting
7. F-19 no privacy policy (store requirement)

## 9.10 30-day plan
- **Week 1:** F-02 (migration and drift check) → F-01 (policies, UI, tests) → F-03 (cron) → F-08 settings. These come first because F-02 has to land before any other schema work.
- **Week 2:** F-06 (comments table and versioning), F-07 (outbox), F-13, F-11.
- **Week 3:** F-04 reset flow, F-09 notification bodies, F-10 function limits, F-05 decision; start F-16.
- **Week 4:** F-12 Crashlytics and alerts, F-18 deploy workflow and dependency scan, F-19 privacy policy, a backup restore drill, a full two-device E2E re-run, and a re-run of this audit's SQL probes.

## 9.11 Verdict: **HIGH RISK**
The security boundary that matters most — one couple's data versus everyone else's — is enforced at the database and held under direct testing, and the session and local-data handling is careful. That is why this is not "not production ready". But production depends on database code that isn't versioned; partners can forge each other's words; real users would lose data in plausible situations with no crash reporting to show it; and account recovery and store requirements are missing. Close the seven blockers before real couples' data goes in.

## Questions for the product owner
1. Should a partner be able to delete (or edit) the other partner's messages, comments or memories? (F-01)
2. Is losing all photos acceptable when both phones are lost, or must there be a recovery option? (F-05)
3. Should any notification show content on the lock screen? (F-09)
4. Is iOS in scope for release? There is no `ios/Runner/GoogleService-Info.plist`, so iOS push is not configured.
5. Who added the production-only objects in F-02, and is the dashboard SQL editor used for schema changes?
