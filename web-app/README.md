# Days Together for web

A web companion to the phone app, on the same Supabase backend. [The plan](../docs/web/architecture-proposal.md) is done up to Phase 3: the foundation and the design system. **There is no sign-in and no feature screen yet.**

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
| `npm run build` then `npm run e2e` | Builds, then tests the built server in a browser. `PLAYWRIGHT_CHANNEL=chrome` uses the installed Chrome |
| `docker compose up --build` | The container behind nginx, on http://localhost:8080 |

## Configuration

`SUPABASE_URL` and `SUPABASE_ANON_KEY` are read when the server runs, not when it is built, so one image serves every environment. Both reach the browser. A `service_role` or `sb_secret_` key is refused: pages fail and `/api/health` answers 503.

## Layout

```text
src/app/            routes only
src/core/           configuration, di, dates, errors, logging, security, supabase
src/shared/         components and helpers any module may use
src/modules/<name>/ domain, application, infrastructure, presentation; public through index.ts
```

To add a feature: define its interface in `domain/`, implement it in `infrastructure/`, register it in `core/di/container.ts`, and reach it from a component with `useContainer()`. Today only `authentication` and `workspace` have implementations; the other modules are interfaces.

## Design

The phone's design system on the web: Keepsake Paper in light, Midnight Ink in dark, its three typefaces, its corner sizes and its one easing curve. Tokens are in `src/app/globals.css`.

To see every component, set `DESIGN_PREVIEW=1` and open `/design`. It is a 404 otherwise; leave it unset in production.

- Colours come from tokens only, and Tailwind's own palette is switched off. Tokens already hold both themes, so `dark:` is never needed.
- shadcn/ui names are kept. `primary` is the rose fill, `primary-text` is rose as text, and `accent` is only the hover tint.
- Serif is for headlines and words the couple wrote. Everything else is sans; dates and counts are mono.
- Add a shadcn/ui component when a screen needs it: copy its source into `src/shared/components/ui/`, then swap its `cn` import for ours and drop its `dark:` classes.
- Animate a change of state, briefly. Reduced motion is handled in one place.

## Rules that are easy to break

- Import `z` from `@/core/validation`, not from `zod`, or it tries `eval` and the page's policy refuses.

- Dates come in two kinds; read `src/core/dates/wall-clock.ts` before touching one.
- Name the columns you select. `*` on `couples` also fetches the recovery code's hash.
- Sign out with `scope: 'local'`, or the phone is signed out too.
- Never create, publish or replace the couple's photo key from the web.
- Log event names and error codes, never ids, emails or anything a partner wrote.

## Before going live

Put TLS in front of the proxy; `compose.yaml` listens on this computer only.
