---
name: graphify
description: Answer a code-structure question about this repo using the Graphify code graph (definitions, callers, change impact, linked tests, file dependencies, "how does X work"). Use when the user types /graphify <question>.
argument-hint: <question about the code, e.g. "who calls updateSession">
---

# /graphify

Answer the user's question — `$ARGUMENTS` — from the Graphify code graph for this repository.

## 1. Load the tools

Graphify tools are deferred MCP tools. Load the ones you need in one call before using them, e.g.:

`ToolSearch("select:mcp__claude_ai_Graphify__graphify_find,mcp__claude_ai_Graphify__graphify_callers,mcp__claude_ai_Graphify__graphify_impact,mcp__claude_ai_Graphify__graphify_tests_for,mcp__claude_ai_Graphify__graphify_file_neighbors,mcp__claude_ai_Graphify__graphify_node,mcp__claude_ai_Graphify__query_graph,mcp__claude_ai_Graphify__list_repositories")`

## 2. Identify the repository

Run `git remote get-url origin` and derive `owner/name`. Pass it as `repository_id`. If `list_repositories` shows the repo isn't indexed or isn't ready, tell the user, suggest `graphify_help("setup")`, and stop — don't fake an answer.

## 3. Pick the tool

| Question shape | Tool |
|---|---|
| Where is X defined? | `graphify_find` |
| Who calls X? | `graphify_callers` |
| X and its neighbours | `graphify_node` |
| What breaks if I change X? | `graphify_impact` (`include_risk=true`) |
| Which tests cover X / this file? | `graphify_tests_for` |
| What does this file import / who imports it? | `graphify_file_neighbors` |
| How does X work / where is behaviour Y handled? | `query_graph` |

If a symbol tool refuses because several definitions share the name, pick the right candidate id from its list (prefer `lib/` over `test/` unless asked) and retry.

If no question was given, ask what they want to know.

## 4. Check freshness

Each result carries `commitSha`. Compare with `git rev-parse HEAD`:

- **Equal** and coverage not partial → trust the result as is.
- **Different** → run `git diff --name-only <commitSha> HEAD`; for any result files in that list, read the current file before relying on them. Note the staleness in the answer.
- **Empty or partial** → fall back to Grep/Read for that part.

## 5. Answer

Answer briefly, citing locations as `path:line`. Respect this repo's architecture rules from CLAUDE.md when interpreting impact (e.g. cross-feature access only via `*_controller.dart` / `*_state.dart`; `core/` and `shared/` never import `features/`) — flag it if the graph shows a violation.
