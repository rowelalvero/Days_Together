# ADR-014: Web Companion — Clean Architecture and a Composition Root

## Status
Accepted (2026-12-25). Applies to `web-app/` only.

## Context
ADR-003, ADR-009 and ADR-010 keep the Flutter app light on purpose: repositories for three tables, no use-case layer by default, and no container beside `ProviderScope`. The web companion's brief requires the opposite: repository interfaces, use cases, constructor injection and one composition root.

The web app also runs code in two places. A server that shared one Supabase client between requests could answer one couple with another's session, so how long a client lives is a security matter there. It isn't on the phone.

## Decision
- Each module has `domain/`, `application/`, `infrastructure/` and `presentation/`, created when it has something to hold. Other modules import it through `index.ts` only.
- `core/di/container.ts` is the only file that picks implementations. It is a plain function with no DI library: one container per request on the server, one per signed-in session in the browser.
- A read with no rules calls the repository interface directly. A use case exists only when there is something to orchestrate.
- Repositories return domain types and throw only `AppError`. Rows are validated where they enter.
- ESLint enforces the boundaries, and `architecture.test.ts` proves the rules fire.

## Consequences
The two clients are organised differently, so a pattern from one is not a precedent for the other. The Flutter ADRs are unchanged.

## Rejected alternatives
- **A DI library:** needs decorators or string tokens to do what one typed function does.
- **The Flutter approach on the web:** a global client is unsafe on a server that handles many users.
