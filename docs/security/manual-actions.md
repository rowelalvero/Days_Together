# Manual security actions

These steps cannot be done from the repository. None of them is recorded as
done here until a person performs it and updates its status.

## Status (checked against production on 2026-12-06)

| § | Step | Status |
|---|---|---|
| 1 | Rotate the Firebase key | Done; a successful push with the new key is still to be confirmed |
| 2 | Purge the key from git history | Done |
| 3 | Private storage buckets | Server side done; in-app check outstanding |
| 4, 5, 7 | Phase 0, 1 and re-audit migrations | Done |
| 6, 8 | Ship the app build | **Not done** (the server side of §8 is done) |
| 9 | Phases 5–7 | Done, except release signing (step 5) |
| 10 | Password reset settings | **Not done** |
| 11 | Crashlytics | **Not done** |
| 12 | Privacy policy | Published; Play Console **not done** |
| 13 | Auth settings | **Not done** |

Every migration is applied: 65 are recorded, the latest `20261206170000`. The
schema fingerprint matches a database built from this repository.

## 1. Rotate the leaked Firebase service-account key (audit F-01) — DONE (2026-12-06; push check pending)

Done on 2026-12-06:

- A new JSON key was created for the Firebase service account.
- It was stored as the `FIREBASE_SERVICE_ACCOUNT_JSON` Supabase secret.
- The older keys were deleted in Google Cloud.

Still to confirm: a successful partner push afterwards (step 5). The function logs showed no push call since the rotation when this was recorded.

Use the pinned CLI (`npx -y supabase@2.107.0`). The latest CLI rejects `[inbucket]` in `config.toml`. In Windows PowerShell 5.1, set the secret from Git Bash or the dashboard instead, because PowerShell strips the JSON's inner quotes.

The original procedure:

A service-account private key for Firebase project `days-together-2f484` was
committed in `4c7e2f7` and later rewritten out of branch history. The rewrite
does **not** make it safe: the key was valid while it was in history, a local
backup ref still contains it, and whether it ever reached GitHub can't be
determined from a clone.

1. Google Cloud console → IAM & Admin → Service Accounts → the account in the
   leaked file → **Keys**. Delete the key whose ID matches `private_key_id` in
   the local `service-account.json`. Deleting it is what makes the leaked
   copy useless.
2. Create a new JSON key for the same account (or a new account limited to
   the *Firebase Cloud Messaging API Admin* role, which is all
   `send-push-notification` needs).
3. Store it only as the Supabase secret the edge function reads:
   `supabase secrets set FIREBASE_SERVICE_ACCOUNT_JSON="$(cat new-key.json)"`.
   Never in the repository. `.gitignore` and `test/secret_scan_test.dart` now
   block it.
4. Delete the old `service-account.json` from your disk, and the new key file
   once it is stored as a secret.
5. Send a test push (pair two test accounts, send a chat message) to confirm
   the function still authenticates.

## 2. Purge the key from local git history (audit F-01) — DONE (verified 2026-12-06)

Verified on 2026-12-06:

- **Local repository is clean.** `refs/original` is gone and commit `4c7e2f7` no longer exists locally. No ref, reflog entry or stash touches a key file, and `service-account.json` is not on disk (`.gitignore` blocks it).
- **No key material in any object.** A scan of all 4,565 blobs, unreachable ones included, found no private-key line and no RSA key body. The 8 objects that mention the key format are the push function's code and two design docs.
- **GitHub doesn't appear to serve it.** The repository is public, and GitHub's API answers "No commit found" for `4c7e2f7`. Only the abbreviated SHA was available to test, so this is good evidence but not proof. Rotation (step 1) is what makes any surviving copy useless.

The commands below were the original procedure, kept for reference:

`refs/original/refs/heads/master` (left by `git filter-branch`) still
references commit `4c7e2f7`. After step 1:

```bash
git update-ref -d refs/original/refs/heads/master
git reflog expire --expire=now --all
git gc --prune=now
git log --all --oneline -- service-account.json   # must print nothing
```

If the commit was ever pushed, GitHub may still serve it by SHA. Rotation
(step 1) is the actual fix; ask GitHub Support to purge cached views if the
repository is or was public.

## 3. Verify bucket privacy on the hosted project (audit F-02) — SERVER SIDE DONE (2026-12-06)

Verified on 2026-12-06:

- Steps 2–3: all four buckets are private (`avatars`, `love-notes`, `timeline` and `vault-photos`).
- Step 4: a public URL to an object in each of `timeline`, `avatars` and `love-notes` returns 400.
- Not yet done: step 5, the in-app check that both partners still see photos and a third account doesn't.
- `vault-photos` belongs to the removed Secret Vault feature. Nothing uses it, and it can be deleted.

The original steps:

Migration `20261003000000_enforce_private_storage_buckets.sql` sets
`public = false` on every Days Together bucket when it is pushed. Before
pushing:

1. Confirm that every install runs a build with signed URLs (any build after
   the 2026-08-20 storage work). Older builds show no images once the buckets
   are private. See `supabase/manual/README.md` step 3.
2. `supabase db push`. The migration aborts on its own, leaving the buckets
   unchanged, if the storage read policies that signing depends on are
   missing.
3. In the SQL editor: `select id, public from storage.buckets;` — every row
   must show `public = false`.
4. From outside the project, pick a real object path and request its public
   URL; it must fail:
   `curl -s -o /dev/null -w '%{http_code}\n' 'https://<project>.supabase.co/storage/v1/object/public/timeline/<path>'`
   Expect 400/404, not 200.
5. In the app, confirm both partners still see photos, and a third account
   cannot.

Legacy media is not deleted or rewritten by any of this.

## 4. Apply the Phase 0 database migrations to the hosted project — DONE (applied; verified 2026-12-06)

`20261003000000` … `20261003000300` have only been applied to the local stack
(`supabase db reset`). Pushing them changes pairing for everyone:

- Pairing codes become 8 characters. App builds from before this change
  reject 8-character input client-side, so **ship the matching app build
  first** (or together with the push).
- A `join` failure now returns `{success:false, error_code}` instead of
  raising. Older builds show the server's `error` text.

## 5. Apply the Phase 1 database migrations to the hosted project — DONE (applied; verified 2026-12-06)

The optional clean-up below (clearing recovery codes on couples with an empty slot) was not run. On 2026-12-06 both production couples had an empty slot. Recovery fills an empty slot, so clearing their codes would also end their ability to recover.


`20261003010000` … `20261003010400` have only been applied locally. Effects
when pushed:

- Every outstanding recovery code of a couple where someone has *already*
  unlinked stays valid until the next unlink, deletion, or regeneration --
  the migration fixes the unlink path going forward, it does not retroactively
  rotate codes. To close existing exposure, consider (product decision)
  nulling recovery codes on couples that currently have an empty slot:
  `update couples set recovery_lookup_key = null, recovery_code_hash = null,
  recovery_code_generated_at = null where partner_a_id is null or partner_b_id is null;`
- Stored partner email addresses on `couples` are cleared (irreversible; the
  values drove nothing but the removed slot logic).
- Builds that still write `couples.is_premium` get a permission error on that
  write (it was always silently reverted before). The current build no longer
  sends it.

## 6. Ship the Phase 2 app build — NOT DONE

Ship this together with every later client change. That includes §8 step 2, the recovery codes made on the phone (`20261206170000`, whose migration is already applied) and the photo-key backup.


The Phase 2 changes are client-side and only protect devices running a build
that contains them. On older builds, logout still leaves the previous
account's data and notification token behind. Nothing server-side needs to
change.

## 7. Apply the re-audit fix to the hosted project — DONE (applied; verified 2026-12-06)

`20261003020000_pairing_throttle_survives_profile_churn.sql` (re-audit R-01)
has only been applied locally. It removes the client's ability to delete its
own `public.users` row; account deletion is unaffected (it goes through
`delete_current_user()`).

## 8. Phase 3 on the hosted project — STEP 1 DONE; step 2 (app build) NOT DONE

1. Push `20261003030000_private_couple_presence.sql` (the Realtime presence
   policies).
2. Ship the app build that joins presence as a private channel. Older builds
   join it as a public channel, and since public and private channels with the
   same name are separate, their "partner online" indicator won't see users on
   the new build until both phones update.
3. **Do NOT turn off "Allow public access"** in Realtime settings. An earlier
   version of this document said to. It is not needed: verified against the
   real Realtime server (`test/e2e/realtime_e2e_test.dart`), an outsider
   joining the same topic as a public channel sees none of the couple's
   private presence. And every feature stream (`.stream()`) joins a public
   channel, so turning public access off risks breaking all live updates.

## 9. Phases 5–7 on the hosted project — DONE except step 5 (verified 2026-12-06)

Verified on 2026-12-06:

- Steps 1–3:
  - the migrations are applied;
  - both edge functions are deployed, with `storage-cleanup` set to `verify_jwt = false`;
  - `storage_cleanup_url` is in Vault;
  - the hourly job's recent runs all succeeded, and the queue is empty.
- Step 4: no orphan `couples/<id>/` folders exist. The photo buckets hold only their placeholder objects.
- Step 5 (release signing) is done on the build machine, together with §6.


1. Push the remaining migrations: `20261003040000_query_matched_indexes.sql`,
   `20261003050000_drop_legacy_objects.sql`,
   `20261003060000_storage_cleanup_queue.sql`.
2. Deploy both edge functions: `supabase functions deploy send-push-notification`
   and `supabase functions deploy storage-cleanup`.
3. Schedule `storage-cleanup`. Migration `20261206090000` installs pg_cron
   and pg_net, puts a random cron token in Vault and schedules the hourly
   job; the function accepts that token (or the service-role key). Deploy it
   with JWT verification off (`supabase/config.toml` sets this; with the CLI,
   `supabase functions deploy storage-cleanup --no-verify-jwt`). One setting
   per environment, in the SQL editor:
   `select vault.create_secret('https://<project-ref>.supabase.co/functions/v1/storage-cleanup', 'storage_cleanup_url');`
   Without it the job only logs a warning, and queued photos stay queued (not
   lost, not removed). To check it is working:
   `select * from cron.job_run_details where jobid = (select jobid from cron.job where jobname = 'storage-cleanup') order by start_time desc limit 5;`
   and `select status_code, content from net._http_response order by id desc limit 5;`.
   A Postgres-log warning `storage_cleanup_queue: an entry has waited since ...`
   means the queue is stuck; alert on it. A manual run is
   `select public.invoke_storage_cleanup();` as postgres.
4. Couples deleted *before* the migration was applied were never queued. To
   find their leftover folders, list `couples/<id>/` prefixes in the three
   photo buckets whose `<id>` is no longer in `public.couples`, check them,
   and remove them with
   `supabase storage rm ss:///<bucket>/couples/<id> -r --experimental --yes`.
5. Release signing: create `android/key.properties` and the upload keystore
   on the build machine (not in the repository) before `flutter build
   appbundle`; without it the release build now stops with an error instead
   of silently producing a debug-signed bundle.

## 10. Password reset on the hosted project (audit F-04) — NOT DONE

The app sends reset emails whose link opens `daystogether://app/reset-password`.
Two dashboard settings decide whether that works in production; neither can be
set from a migration.

1. **Allow the redirect.** Authentication → URL Configuration → Redirect URLs:
   add `daystogether://app/reset-password`, and for the web app
   `https://<its address>/auth/reset`. Without it, Supabase sends the link
   to the Site URL instead and the app never sees it.
2. **Send real email.** Supabase's built-in email service only delivers to the
   project team's own addresses, at a few messages an hour, so users never get
   a reset (or sign-up confirmation) email. Configure custom SMTP under
   Authentication → Emails → SMTP Settings, using a provider such as Resend,
   Postmark or SES with a verified sending domain.
3. Optionally reword the "Reset password" email template (Authentication →
   Emails → Templates). Keep `{{ .ConfirmationURL }}` as the link.

To check it: on a phone with the new build, Forgot password → open the email
on that phone → the app asks for a new password → sign out → sign in with it.
The link must be opened on the phone that asked (PKCE).

## 11. Crash reporting (audit F-12) — NOT DONE

The app reports crashes to Firebase Crashlytics from release builds.

1. **Turn Crashlytics on** in the Firebase console (Build → Crashlytics) for
   the Android app. The first release build that crashes, or a test crash,
   completes the setup.
2. **iOS has no Firebase configuration at all** (no
   `ios/Runner/GoogleService-Info.plist`), so neither push notifications nor
   crash reports work there. Register the iOS app in the Firebase project,
   add that file to the Runner target, and Crashlytics' dSYM upload build
   phase (`flutterfire configure` does both).
3. **Alerts.** In Crashlytics, enable email alerts for new fatal issues and
   regressions. In Supabase (Logs → Alerts, or a log drain), alert on edge
   function 5xx responses (`send-push-notification`, `storage-cleanup`) and on
   the Postgres warning `storage_cleanup_queue: an entry has waited since`.

Reports never carry who sent them or what they wrote: see "Crash reporting"
in `CLAUDE.md`. Don't add `setUserIdentifier` or user-data custom keys.

## 12. Privacy policy (audit F-19) — PUBLISHED; Play Console NOT DONE

Step 1 is done. The policy is published from `gh-pages`, and the URL returned 200 on 2026-12-06. Steps 2 and 3 are not done yet.


The app links to `https://rowelalvero.github.io/Days_Together/privacy-policy/`
(`AppConfig.privacyPolicyUrl`). Until it is published that link is a 404.

1. **Publish** `legal/privacy-policy.html` as `privacy-policy/index.html` on the
   `gh-pages` branch. That branch holds only the published pages, so Pages
   never serves the rest of the repo.
   Then in GitHub → Settings → Pages, choose "Deploy from a branch",
   `gh-pages`, `/ (root)`. Re-publish whenever the policy changes, and update
   its effective date.
2. **Google Play Console:** put the URL under App content → Privacy policy,
   and fill in the Data safety form to match the policy:
   - Personal info: email, name, and optionally phone, address and health details.
   - Messages, photos, and other user-generated content.
   - App activity.
   - Crash logs and diagnostics.
   - Device or other IDs (FCM token, Crashlytics installation ID).
   - Encrypted in transit: yes. Users can request deletion: yes, in the app.
   - Data shared with third parties: no; Supabase and Google act as service providers.
3. **App Store** (when iOS ships): the same URL, and matching privacy
   nutrition labels.
4. **Before anything changes what the app stores or who sees it**, update the
   policy first. `test/privacy_policy_test.dart` checks its key statements.


## 13. Auth settings on the hosted project (audit F-08) — NOT DONE

These are dashboard settings: no migration or API call this repo makes can
set them. This section is the record of what production should use.
`supabase/config.toml` keeps the same values locally, except email
confirmation (see the table).

| Setting | Dashboard location | Production value | Local `config.toml` |
|---|---|---|---|
| Minimum password length | Authentication → Sign In / Providers → Email | **8** | `minimum_password_length = 8` |
| Leaked password protection (HaveIBeenPwned) | Authentication → Sign In / Providers → Email (Pro plan) | **On** | not available locally |
| Confirm email | Authentication → Sign In / Providers → Email | **On** | off, so e2e sign-ups get a session straight away |
| Secure password change | Authentication → Sign In / Providers → Email | **On** | `secure_password_change = true` |
| Secure email change (both addresses confirm) | Authentication → Sign In / Providers → Email | **On** | `double_confirm_changes = true` |

1. **Configure SMTP first** (section 10, step 2). With "Confirm email" on and
   no working email, nobody can finish signing up.
2. **Set the values above.** The app already handles each of them:
   - It requires 8+ characters when signing up or resetting a password, and
     still lets accounts with older 6-character passwords sign in.
   - A breached password gets "That password has appeared in a data breach".
   - After sign-up with confirmation on, it shows "Verification link sent".
   - A password change that needs a recent sign-in asks you to sign in again.
     The reset link counts as a fresh sign-in.
3. **Check the result.** The Supabase security advisor should no longer
   report "Leaked password protection disabled". Then sign up on a phone with
   a 7-character password, which is refused, and with `password123`, which is
   refused as breached.

Leaked-password protection is checked by Supabase against HaveIBeenPwned using
only the first five characters of the password's SHA-1 hash (k-anonymity), so
no password or account detail leaves Supabase.
