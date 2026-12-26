# Days Together Web: architecture proposal

Status: **approved 2026-12-25** (D1 to D5 as recommended). Based on [phase-1-architecture-audit.md](phase-1-architecture-audit.md).

## 1. System

```mermaid
flowchart LR
  subgraph Browser
    UI[React components] --> UC[Use cases] --> RI[Repository interfaces]
    RI --> SR[Supabase repositories]
    PC[Photo crypto and key store]
  end
  subgraph Next[Next.js server]
    MW[Session refresh and route guard]
    RH[Route handler: partner notice]
  end
  subgraph Supabase
    AU[Auth]
    DB[(Postgres: RLS, triggers, RPCs)]
    RT[Realtime]
    ST[Storage: ciphertext only]
    EF[send-push-notification]
  end
  FL[Flutter app] --> Supabase
  SR --> DB
  SR --> RT
  SR --> ST
  PC -. decrypts locally .-> SR
  UC --> RH -->|user's own token| EF
  MW --> AU
```

Postgres stays the only authority. The browser holds the anon key and the user's token. No service-role key exists anywhere in the web app.

## 2. Decisions for approval

### D1. FastAPI: leave it out for now (recommended)

The brief lists FastAPI as mandatory in section 3 but conditional in section 4. Everything it would own already runs in Postgres: approval workflow, authorship, validation, rate limits.

- With the user's token, FastAPI adds a hop and a deployment but no security, because clients can still call Supabase directly.
- With the service-role key, it bypasses RLS and becomes a second place to enforce every rule.
- The phone would not use it, so rules placed there would not be shared.

Add it when a real need appears, such as a private AI integration. Until then the FastAPI, SQLAlchemy, Alembic, Pytest and MinIO items do not apply. If you want it anyway, it should forward the user's token and never hold the service-role key.

### D2. Photos: unlock with the recovery code (recommended)

Works with today's backend. The alternative, linking a browser by QR code from the phone, is friendlier and avoids typing the code into a web page, but needs a migration and Flutter changes. It can follow later.

### D3. Close gaps S-01 and S-02 first (recommended)

Two new migrations with pgTAP tests: author-only overwrite and delete for stored photos, and own-answer-only writes for daily questions. Both affect the phone app, so its upload, edit and answer flows must be checked against them. In particular, the phone currently writes the whole `answers` object, so S-02 must tolerate that or ship with a phone fix.

### D4. Location: `web-app/` in this repository (recommended)

Keeps web beside the migrations, notice catalogue and Dart sources it is tested against. CI gets a separate job.

### D5. Version 1 scope

- **In:** sign in, sign out, password reset, dashboard, memories, activities (bucket list and calendar), anniversary, chat, photo gallery, deletion requests, profile and notification settings.
- **Out:** sign-up, pairing, recovery, unlink and account deletion (stay on the phone, which owns the keys), canvas editing, web push, and everything in audit section 3.

## 3. Frontend structure

```text
web-app/src/
  app/            (auth)/ (dashboard)/ api/partner-notice/ layout.tsx providers.tsx
  core/           di/ errors/ configuration/ security/ dates/ realtime/
  modules/<name>/ domain/ application/ infrastructure/ presentation/
  shared/         components/ hooks/
```

Modules: `authentication`, `workspace`, `dashboard`, `memories`, `activities`, `anniversary`, `chat`, `photos`, `deletion-requests`, `settings`. A module imports another only through its `index.ts`. Lint rules enforce this and ban Supabase imports outside `infrastructure/` and `core/`.

## 4. Dependency injection

Plain constructor injection with one composition root. No DI library and no global container.

```ts
// core/di/container.ts
export function createContainer(deps: { supabase: SupabaseClient; notices: PartnerNotifier }) {
  const memories = new SupabaseMemoryRepository(deps.supabase);
  return { createMemory: new CreateMemory(memories, deps.notices) };
}
```

- **Browser:** created once per signed-in session, passed by React context, and discarded when the user changes.
- **Server:** created per request, so one user's client can never serve another.
- **Tests:** call the constructors, or a test container, with in-memory repositories.
- Reads with no rules go from a query hook to the repository interface. Use cases exist where there is something to orchestrate (write, notify, upload, resolve a conflict).

## 5. Key behaviours

- **Session:** `@supabase/ssr` cookies. They must be readable by the browser client for Realtime, so they are not `HttpOnly`; a strict nonce-based CSP and no third-party scripts are therefore required. The server guard verifies the user with Supabase and does not trust the cookie alone. It is for navigation only; RLS is the boundary.
- **Sign-out:** `scope: 'local'`, then clear the query cache, channels and photo key.
- **Realtime:** one shared channel per couple; a change makes TanStack Query load the affected lists again. Load the snapshot after the subscription is confirmed, refetch on reconnect.
- **Memory edits:** `update_timeline_item` with the expected version; on `conflict`, show the newer version instead of overwriting.
- **Chat:** client-made ids and upsert retries, as on the phone; keyset paging.
- **Errors:** typed application errors mapped once from Postgres codes (`RL429`, `42501`, `23514`) and RPC `error_code`s.
- **Logging:** structured, with no message text, emails, tokens or ids, matching the phone's rule.
- **Rate limits:** the existing Postgres and Auth limits.
- **Look:** the phone's tokens and fonts, starting with Keepsake Paper (light) and Midnight Ink (dark). Flat surfaces, no glows.

## 6. Versions

Latest mutually compatible on npm, 2026-12-25. Installed ones are locked in `web-app/package-lock.json`; the rest are added by the phase that first uses them.

| Package | Version | Package | Version |
|---|---|---|---|
| next | 16.5.3 | react-hook-form | 7.94.0 |
| react | 19.3.1 | zod | 4.6.7 |
| typescript | 6.0.3 | recharts | 3.11.3 |
| tailwindcss | 4.3.5 | sonner | 2.0.8 |
| @supabase/supabase-js | 2.121.0 | date-fns | 4.4.0 |
| @supabase/ssr | 0.12.7 | lucide-react | 1.96.0 |
| @tanstack/react-query | 5.108.9 | hash-wasm (added, for Argon2id) | 4.13.0 |
| vitest | 5.1.2 | @playwright/test | 1.66.1 |

`supabase-js` needs Node 22 or later. TypeScript stays on 6.0 because `eslint-config-next` and `typescript-eslint` accept only versions below 6.1, and ESLint on 9 because the config's React plugin does not accept 10; npm marks ESLint 9 as no longer supported, so move when the plugin does. TanStack Table, Recharts and React Bits are added only when a screen needs them.

## 7. Testing

| Layer | Tooling |
|---|---|
| Use cases, dates, error mapping | Vitest with in-memory repositories |
| Components | React Testing Library |
| Dart and TypeScript agreement | Shared vectors for key backup, photo format, milestones, wall-clock dates, daily questions and notice names |
| Security rules | Existing pgTAP suites, plus direct API attempts as each partner and as an outsider |
| Journeys, two-partner Realtime, responsive layout | Playwright against a local Supabase stack |

Each scenario the brief requires, and the browser test in `web-app/e2e/` that covers it:

| Scenario | Test |
|---|---|
| Sign-in and sign-out; restored and expired sessions; no access without one | `auth` |
| Two-person workspace; isolation from other accounts, also by direct calls | `auth`, and the outsider test in each feature |
| Memories: adding, editing, conflicting edits | `memories` |
| Deletion only with the author's approval, also by direct calls | `journeys`, `home` |
| Chat ownership | `chat` |
| Live updates, lost connections, an unreachable site, unlinking | `live` |
| Photo upload, encryption and access | `photos` |
| Server errors, limits, a lost answer | `journeys`; offline messages in `chat` |
| Every page at 320, 768 and 1440 pixels, with accessibility checks | `journeys`; components in `design` |
| The phone app: its own Dart code against the open website | `phone` |

**Environment blocker:** integration and end-to-end tests need a Supabase stack, which needs Docker or Podman. This PC has neither, and only 8 GB of RAM. Options: run them in GitHub Actions, where the existing CI already starts Supabase, or use a separate hosted test project. Never production.

## 8. Checklist

- [x] Phase 1: audit and proposal
- [x] Approval of D1 to D5
- [x] Migrations for S-01 and S-02, with tests
- [x] The full pgTAP suite passes on a real Supabase stack (CI, 2026-12-25, commit `0dd6f95`)
- [ ] Both migrations applied to production, by the owner
- [x] Phase 2: foundation (strict TypeScript, modules, DI, errors, config, test setup)
- [x] Phase 2: the CI job and the container files have run once (same run)
- [x] Phase 3: design system (tokens, type, colour, shadcn/ui, responsive shell, navigation, shared components)
- [x] Phase 4: authentication and workspace (CI against a real local Supabase, 2026-12-25, commit `b58debe`)
- [ ] Google sign-in on the web: undecided. It needs a web client and redirect address set up by the owner; until then those users set a password through the reset link
- [ ] Production allows the web's reset address and sends real email, by the owner (`docs/security/manual-actions.md`, section 10)
- [x] Phase 5: features (memories, photos, activities, anniversary, chat, deletion requests, settings, dashboard) (CI against a real local Supabase, 2026-12-26, commit `cb29723`)
- [x] Phase 6: Realtime and cross-client checks with Flutter (CI against a real local Supabase, 2026-12-26, commit `04d9f56`)
- [x] Phase 7: security, performance, accessibility and dependency audits ([report](phase-7-audit.md)) (same run)
- [ ] Phase 8: end-to-end tests. Written; all pass against a stand-in database in Chrome, Firefox and WebKit, Safari's engine (2026-12-26). They found one bug, since fixed: a page that couldn't be fetched reloaded the tab and lost what was being typed. Left: the run in CI

### Where each deliverable is

| Deliverable | Where |
|---|---|
| Audit report, inventory of tables, calls, functions and storage | [Phase 1 audit](phase-1-architecture-audit.md) |
| System diagram, frontend structure, dependency injection, testing strategy, versions | Sections 1, 3, 4, 7 and 6 here |
| Backend architecture, database and API integration | Section 1 here and section 6 of the audit: the existing Supabase backend, with no service added (D1) |
| Security and performance report | [Phase 7 audit](phase-7-audit.md) |
| Environment template, deployment | `web-app/.env.example`, `Dockerfile`, `compose.yaml`, `deploy/nginx.conf` |
| Developer documentation | [web-app/README.md](../../web-app/README.md) |
