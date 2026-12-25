# Days Together Web: Phase 1 architecture audit

Date: 2026-12-25. Commit audited: `513f4e8`. Companion: [architecture-proposal.md](architecture-proposal.md).

**How it was done.** Read from source and migrations, not from the docs. Nothing in production was queried and no local Supabase stack was run (this PC has no Docker or Podman), so database findings are marked *static*: they follow from the SQL but were not executed. Production facts are quoted from `docs/security/manual-actions.md` (2026-12-06). One thing was executed: the photo-key compatibility test in section 4.

## 1. Conclusion

The backend is ready for a second client. Tenant isolation, authorship, partner-approved deletion and rate limits live in Postgres, so a web client gets them by using the same API. The work is in five places where the phone's behaviour is **not** in the database: photo keys, partner notifications, dates, daily prompts and sign-out.

## 2. Blockers and compatibility risks

| ID | Finding | Effect on web | Resolution |
|---|---|---|---|
| W-01 | Each user has **one** key slot: `users.public_key`, and `couple_key_exchanges` is keyed `(couple_id, recipient_user_id)`. The design assumes one device per user. | If web publishes its own public key, the partner's phone sees a changed key and withholds photos until confirmed, and the user's phone can no longer unwrap new keys. | Web never publishes a key, wraps a key, or creates one. It unlocks photos with the recovery code (section 4). |
| W-02 | `supabase-js` `signOut()` defaults to `global`. The Dart library (gotrue 2.27.3) defaults to `local`. | A plain web logout would sign the user's phone out and stop its pushes (invariant S12). | Always pass `{ scope: 'local' }`; pin it with a test. |
| W-03 | `send-push-notification` answers the CORS preflight without `Access-Control-Allow-Headers` (`index.ts:18`), so a browser cannot send it `Authorization` (*static*). | Browser calls fail; the partner gets no push. | Call it from a Next.js route handler with the user's own token. No backend change. |
| W-04 | Pushes are sent by the client after a write, not by the database. | Web writes that skip this are silent on the partner's phone. | Each write use case sends the matching `PartnerNotice` name. |
| W-05 | Dates use two conventions. Memories are stored as true UTC (`toUtc()`). `couples.start_date`, calendar events, gift dates and capsule open dates are written with `toIso8601String()` and no offset, so Postgres stores the phone's **wall-clock digits as if UTC**. | A normal `new Date()` shifts anniversaries and events by the timezone offset, often to the wrong day. | One date module with two named types: *instant* and *wall-clock*. Contract tests per column. |
| W-06 | The daily question is chosen on the phone from a hardcoded list, by day of year (`daily_mood_controller.dart`). "Today" is the device's local date. | A different list or order gives the partners different questions. | Reuse the row if it exists; otherwise use a list generated from the Dart source, with a drift test. |
| W-07 | `web/` is already Flutter's web target. | The Next.js app cannot live there. | Use `web-app/`. |
| W-08 | Production had 65 migrations applied, but the matching phone build was **not shipped** (manual-actions sections 6, 8). | Photo unlock needs a key backup that only that build creates. | Ship the phone build before web photos go live. |

## 3. Requested features the schema does not support

The brief says not to invent domain capabilities, so these are out unless you approve a migration.

| Requested | Reality |
|---|---|
| Chat read status | No column, table or client code. Only sending / sent / failed exists. |
| Memory categorization | No category. A memory has a mood, location, date and pin. |
| Memory privacy | None. Every memory is visible to both partners. Only gift reminders are private. |
| Photo albums | None. A gallery can be derived from memory photos (at most 3 each). |
| Activity history | `relationship_activities` was dropped; the recent-activity list is local to each phone. |
| List of active sessions | No client API. "Sign out other devices" is possible. |
| Message editing | The phone has none. Senders can delete their own messages. |

"Activities" maps to the bucket list (scheduled, completed) and calendar events. "Anniversary" maps to `couples.start_date` plus milestone maths in `relationship_milestones.dart` and `date_helper.dart`.

## 4. Photo encryption on the web

Photos (memories, note-its, avatars) are AES-256-GCM ciphertext under one couple key, stored as nonce + ciphertext + tag. The server cannot decrypt them, and neither may Next.js or FastAPI.

**Route that needs no backend change:** `get_couple_key_backup()` returns the couple key sealed under the recovery code's secret half (Argon2id, 19 MiB, 2 passes; AES-GCM bound to the couple id). Any member may read it. The browser asks for the recovery code, derives the key locally and opens the backup.

**Tested:** a backup, verifier and photo produced by the app's real Dart classes were opened with Node's Argon2id and WebCrypto. The key matched, the photo decrypted, the verifier matched, and a wrong code was refused. Not tested in a browser: that needs a WASM Argon2id (`hash-wasm`), because WebCrypto has none.

**Rules**
- Entering the code only unlocks photos. It must never call `recover_relationship_with_code` or `regenerate_recovery_code`; the second destroys the existing backup.
- Keep the couple key as a non-extractable `CryptoKey` in IndexedDB, per user. Delete it on sign-out, account change or couple change.
- Never show bytes that fail authentication (invariant S21).
- Without the key, text features work and photos show a locked state.

**Residual risk to accept:** whoever can change the site's JavaScript could capture the recovery code or key. A phone app does not have this weakness to the same degree. A strict CSP and no third-party scripts reduce it but do not remove it.

## 5. Security assessment

**Strong and reusable:** RLS on `is_member_of_couple`; column-level grants on `couples`; author-only edit triggers; `request_deletion` / `resolve_deletion_request`; an RPC allowlist pinned by pgTAP; `RL429` rate limits; server-stamped chat times; push text chosen by the server. Two-user membership is structural: a couple has two partner slots, changed only by RPCs.

**Existing gaps found (all *static*, all affect the phone app today).** Each is limited to a partner acting against the other partner; none crosses couples.

| ID | Severity | Gap |
|---|---|---|
| S-01 | Major | Storage policies let either partner overwrite or delete **any** file in the couple's folder. A direct Storage call can destroy photos in the other's memory without the approval that `deletion_requests` enforces for the row. |
| S-02 | Moderate | `daily_questions` still has the single "couple access" policy, so a partner can rewrite or delete the other's answer. |
| S-03 | Moderate | The phone reads all answers, adds one and writes them back (`daily_mood_controller.dart`), so simultaneous answers can overwrite each other. `answer_daily_question` exists and is atomic, but nothing calls it. |
| S-04 | Minor | `couples` is readable in full by its members, including `recovery_code_hash`. |
| S-05 | Minor | `prune_push_tokens_if_signed_out` treats any live session as signed in. A web session will keep pushes flowing to a phone whose own session was revoked. |

**Update, 2026-12-25:** migrations `20261225100000` and `20261225100100` close S-01, S-02 and S-03 (invariants S24, S25). They are written and tested but **not applied to production**, so the gaps are still open there. S-04 and S-05 remain.

S-01 and S-02 conflict with the brief's rule that partner approval can never be bypassed by direct API calls. Fixing them takes new migrations that also affect the phone, so they need your approval.

## 6. Inventory

**Migrations:** 65 files, `20260621000000` to `20261206170000`. Authoritative; production is compared daily by `schema-drift.yml`.

**Client-readable tables:** `users`, `couples`, `timeline_items`, `bucket_list`, `calendar_events`, `love_notes` (chat and note-its), `moods`, `daily_questions`, `love_taps`, `time_capsules`, `topic_cards`, `topic_card_likes`, `gift_reminders`, `license_details`, `deletion_requests`, `user_notification_preferences`, `user_fcm_tokens`, `couple_key_exchanges`.

**Service-role only:** `failed_pairing_attempts`, `pairing_attempt_failures`, `user_recovery_attempts`, `storage_cleanup_queue`, `write_rate_limits`, `time_capsule_messages`, `couple_key_backups`.

**RPCs web should use:** `update_timeline_item` (versioned), `add_timeline_comment`, `delete_timeline_comment`, `toggle_timeline_comment_pin`, `set_timeline_positions`, `answer_daily_question`, `request_deletion`, `resolve_deletion_request`, `get_couple_key_backup`.

**RPCs web must not use in v1:** `create_relationship_workspace`, `join_relationship_with_code`, `recover_relationship_with_code`, `regenerate_recovery_code`, `store_wrapped_key`, `store_couple_key_backup`, `disconnect_relationship_workspace`, `delete_current_user`, `upsert_user_fcm_token`. Most create, move or destroy keys or membership.

**Edge Functions:** `send-push-notification` (user JWT, 26 named notices, 30 a minute) and `storage-cleanup` (cron only).

**Storage:** private buckets `avatars`, `timeline`, `love-notes`; paths `couples/{coupleId}/{feature}/{file}`. Memory photos must end in `.jpg`, or the cleanup trigger ignores them.

**Realtime:** `love_notes` uses row-level changes with keyset paging; other tables stream by `couple_id`. Presence is the private channel `couple_presence_{coupleId}`.

**Tests:** 178 Dart test files, 23 pgTAP suites, Node tests for the functions, and Realtime end-to-end tests. They were not run for this audit.

## 7. Reuse and technical debt

- **Shared as is:** schema, RLS, RPCs, functions, pgTAP suites, theme colours, fonts (Instrument Sans, Spectral, JetBrains Mono).
- **Must be re-expressed in TypeScript:** row mapping, milestone maths, notice choice, photo crypto, chat references (`scrapbook:<id>` and the older `[scrapbook]:<id>`), theme tokens. Dart cannot be imported, so shared test vectors guard against drift.
- **Not suited to web v1:** note-it canvas editing (viewing is fine), licence export, Wrapped, pairing, recovery and unlinking.
- **Debt that matters here:** `CoupleSession` (1,970 lines) and `timeline_controller.dart` (1,479) mix rules with state, so they are references, not reusable services. ADR-009 and ADR-010 reject use cases and DI containers for the Flutter app; the web brief requires them. That is a deliberate difference and needs its own ADR.
- **Docs drift:** older `docs/architecture/` files describe removed features (Secret Vault, home widgets).

## 8. Outstanding production settings that affect web

From `manual-actions.md`: password-reset redirect URLs (section 10) and auth hardening (section 13) were not done. Web also needs its own reset URL allowed, and its origin added to the Google OAuth client if Google sign-in is included.
