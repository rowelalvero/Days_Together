# Phase 7: audit of the web app

2026-12-26, on the production build against the stand-in database (the real migrations and RLS), in Chrome. "Fixed" means fixed in this phase, with a test unless it says otherwise.

## Security

**Holds, tried from outside the pages:** someone outside the couple, and someone signed out, read and changed nothing in the 8 tables that held the couple's data (the other tables were empty here; the pgTAP suites cover them). Nothing private is left in cookies, storage, databases or caches after signing out, and the Back button shows none of it. Pages are never cached. The policy allows no inline script and no foreign one. The push route refuses anything but its own JSON and its known names. No secret and no recovery hash is in a page.

| ID | Severity | Finding | State |
|---|---|---|---|
| W-01 | Minor | No `Strict-Transport-Security`, so a first visit over HTTP could be intercepted each time | Fixed: one year, this host only |
| W-02 | Minor | No `Cross-Origin-Opener-Policy` | Fixed |
| W-03 | Accepted | Session cookies are readable by scripts, because Realtime needs the token. The script policy is what protects them | Keep the policy strict |
| W-04 | Accepted | Sessions are renewed from the web server, so all visitors share its address in Supabase's per-address limit | Fine for this size; watch `auth.renewal_failed` in the log |
| S-01, S-02 | Major, Moderate | Partner can overwrite the other's photos and answers (phase 1 audit) | **Open in production** until the owner applies the two migrations |
| S-04, S-05 | Minor | Recovery hash readable by members; pushes continue to a revoked phone (phase 1 audit) | Open; shared schema, needs approval |

## Dependencies

17 direct, all used. No known vulnerabilities (`npm audit`; CI also checks every lockfile against OSV), registry signatures verified, Dependabot weekly. Licences are MIT, Apache-2.0, BSD, ISC and 0BSD, and LGPL for `sharp`, which Next brings along and this app doesn't call. TypeScript and ESLint stay a major version behind for the reasons in the proposal, section 6.

## Performance

Phone width, processor slowed four times, 1.6 Mbit/s with 150 ms delay.

| | Before | After |
|---|---|---|
| Scripts per page (compressed) | 371–400 kB | 313–342 kB |
| Fonts | 96–136 kB | 59–99 kB |
| Largest content, first visit | 1.1–4.3 s | 0.9–3.9 s |
| Largest content, later visits | not measured | 0.3–1.7 s |
| Layout shift on Home | 0.143 | 0.09 first visit, 0.12 later |

- Zod came with its messages in every language. `src/core/zod-parts.ts` now names what is used.
- Only Latin letters load ahead; the rest load when a page has them.
- Pages connect to Supabase before the scripts ask.
- The daily question keeps its room while loading. What still shifts Home is the notice that your partner asked to delete something, only when there is one.
- **Left:** a first visit on a slow phone is above the 2.5 s advised, because lists load after the scripts. Rendering the first page of each list on the server would fix it.

## Accessibility

axe (WCAG 2.0 to 2.2 A and AA, and best practice) finds nothing on the 14 signed-in pages at four sizes, or on the sign-in and forgotten-password pages at 320 px. Also checked: every page by keyboard, text at 200%, wide text spacing.

| ID | Finding | State |
|---|---|---|
| A-01 | The phone's bottom bar covered whatever had keyboard focus near the bottom | Fixed |
| A-02 | In Windows high contrast, switches, ticks, the chosen day, mood and theme looked the same on and off | Fixed; the test covers the theme choice, the rest was checked by eye |

## Responsive

320, 667, 768 and 1280 px, with very long words. Home scrolled sideways when the couple's title was one long word: fixed. Everything else held.

## Found by the run on GitHub

A live reload and "Show older" cancelled each other: the older page never came, or the reload was lost. Both now wait their turn (`use-older-pages.ts`).

## Not checked

Real phones and Safari itself (WebKit, its engine, is tested since phase 8), screen readers, a production domain with TLS, and load from many users.
