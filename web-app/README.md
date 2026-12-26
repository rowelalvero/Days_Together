# Days Together for web

A web companion to the phone app, on the same Supabase backend. [The plan](../docs/web/architecture-proposal.md) is built through Phase 8, its last. Partners can sign in, reset a password, see their day, keep memories, a bucket list and a calendar, chat, look at and add photos, set their start date, answer deletion requests, and change their name, photo and notification settings.

Open pages update as either partner changes something, on any device, and show when the other is online. Signing up, pairing, recovering or leaving a space, deleting the account and drawing scrapbook notes stay on the phone.

## Run

Needs Node 22.22.2 or later.

```bash
npm ci
cp .env.example .env.local   # then fill it in
npm run dev                  # http://localhost:3000
```

| Command | What it does |
|---|---|
| `npm run lint` | ESLint, including the layer and module rules |
| `npm run typecheck` | Strict TypeScript |
| `npm test` | Unit and component tests; no network |
| `npm run build` then `npm run e2e` | Builds, then tests the built server in a browser. `PLAYWRIGHT_CHANNEL=chrome` uses the installed Chrome; `-- --browser=firefox` or `webkit` another, once `npx playwright install` has fetched it. The tests that sign in are skipped unless `E2E_SUPABASE_URL` and `E2E_SUPABASE_ANON_KEY` point at a local `supabase start`; CI always runs them. With Flutter installed, `E2E_FLUTTER=1` also runs the phone app's own code against the site |
| `docker compose up --build` | The container behind nginx, on http://localhost:8080 |

## Configuration

`SUPABASE_URL` and `SUPABASE_ANON_KEY` are read when the server runs, not when it is built, so one image serves every environment. Both reach the browser. A `service_role` or `sb_secret_` key is refused: pages fail and `/api/health` answers 503.

## Layout

```text
src/app/            routes only
src/core/           configuration, di, dates, errors, logging, realtime, security, supabase
src/shared/         components and helpers any module may use
src/modules/<name>/ domain, application, infrastructure, presentation; public through index.ts
```

To add a feature: define its interface in `domain/`, implement it in `infrastructure/`, register it in `core/di/container.ts`, and reach it from a component with `useContainer()`. A write that must also tell the partner is an action in `application/`; components call the action, not the repository.

## Sessions

- `src/proxy.ts` renews an expired session before a page renders. It decides nothing.
- Every page calls `requireStage()` (`src/core/session/session.ts`), which asks Supabase who the user is and sends anyone at another stage to that stage's page: `/sign-in`, `/reset-password`, `/setup` or `/home`. The layout's call is not enough, because a layout doesn't run again between pages.
- That is navigation. What a user can read or write is decided by RLS alone.
- Signing in, signing out and a changed user all load the page in full, so nothing of the last session stays in memory.
- A reset link comes back to `/auth/reset`. It works only in the browser that asked for it. Production must allow that address: see section 10 of [manual actions](../docs/security/manual-actions.md).

## Live updates

- `src/core/realtime/live-provider.tsx` keeps one feed open per page and reloads the queries a changed table feeds. To make a new query live, add its table to `coupleTables` and its key to `queryOf`. The table must be in the `supabase_realtime` publication; a test checks.
- The feed starts seconds after the channel says it is joined, and nothing changed before that is ever sent. So everything is loaded again each time it starts, also after a lost connection.
- A change is only a signal to load again. What a user may see is still decided by RLS on that load.
- `experimental.useOffline` in `next.config.ts` makes a refresh or a link wait while the site can't be reached. Without it the tab reloads and what was being typed is lost; `live.spec.ts` checks, so watch it when upgrading Next.
- Where the connection is blocked, chat asks every 10 seconds and other pages when you return to them.
- Online status uses the phone's private channel. A page in a hidden tab counts as offline.

## Photos

- Photos are encrypted with the couple's key, in the phone's format (`src/modules/photos/domain/encryption.ts`). The recovery code opens the key in the browser; the code is never sent or kept.
- The recovery code's hash runs in a worker, which is why the page's own policy needs no `wasm-unsafe-eval`. Keep it there.
- The key is stored so that scripts can use it but not read it, for one user in one couple, and is deleted at sign-out.
- A file that fails its check is never shown, not even as plain bytes.
- Photos need a key backup, which the phone app makes. Without one the page says so.

## Design

The phone's design system on the web: Keepsake Paper in light, Midnight Ink in dark, its three typefaces, its corner sizes and its one easing curve. Tokens are in `src/app/globals.css`.

To see every component, set `DESIGN_PREVIEW=1` and open `/design`. It is a 404 otherwise; leave it unset in production.

- Colours come from tokens only, and Tailwind's own palette is switched off. Tokens already hold both themes, so `dark:` is never needed.
- shadcn/ui names are kept. `primary` is the rose fill, `primary-text` is rose as text, and `accent` is only the hover tint.
- Serif is for headlines and words the couple wrote. Everything else is sans; dates and counts are mono.
- Add a shadcn/ui component when a screen needs it: copy its source into `src/shared/components/ui/`, then swap its `cn` import for ours and drop its `dark:` classes.
- Animate a change of state, briefly. Reduced motion is handled in one place.

## Rules that are easy to break

- Import `z` from `@/core/validation`, not from `zod`, or it tries `eval` and the page's policy refuses. A Zod function not used before is added to `src/core/zod-parts.ts`.
- A list with "Show older" uses `useOlderPages`, or a live reload cancels it.
- Something shown as on or chosen only by its colour needs a rule in the high contrast part of `globals.css`.
- Dates come in two kinds; read `src/core/dates/wall-clock.ts` before touching one.
- Name the columns you select. `*` on `couples` also fetches the recovery code's hash.
- Sign out with `scope: 'local'`, or the phone is signed out too.
- Never create, publish or replace the couple's photo key from the web.
- The partner's phone is told through `POST /api/partner-notice`, by name only; the server holds the wording. A failed notice never fails the write.
- Log event names and error codes, never ids, emails or anything a partner wrote.

## Before going live

Put TLS in front of the proxy; `compose.yaml` listens on this computer only. What terminates TLS must send `X-Forwarded-Proto: https`, or the session cookies are not marked `Secure`.
