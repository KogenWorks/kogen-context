# Rank Elixir defp and defmodule as definitions

Slug: rank-elixir-defp-and-defmodule
Model: not applicable — ranking classifies each matching line from its own text and file extension, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-elixir-defp-and-defmodule/acceptance.feature
- features/steps/rank-elixir-defp-and-defmodule__steps.js

A ranked search (`kogen-context request` with `"order":"ranked"`) in Elixir source treats a line that declares a private function with `defp` or a module with `defmodule` as a definition, exactly as `def` already is. With `max_matches` 1, a search for `dispatch` returns the line `defp dispatch(scope, req, now) do` instead of an earlier call `dispatch(scope, req, now)` in a path that sorts first, and a search for `Studio.Loop` returns `defmodule Studio.Loop do` instead of an earlier `alias Studio.Loop.Queue`. Without truncation the definition is listed before the call or reference. The fix is in the definition-keyword test of `is_definition` in `src/rank.rs`; a change to the tests alone leaves the CLI wrong.

Unchanged: the keywords already recognised, including public `def` and the Go definition forms; the boundary checks (the keyword stands alone and the literal is not followed by an identifier character); comments stay comments; every other language, so `defp` and `defmodule` are not definitions outside Elixir files; the tiers and their order; the default path order; `truncated`; and the version 1 request and packet schemas. Nothing is removed from the product, and no setting, option, fallback or code comment is added.

## Decisions
- `defp` and `defmodule` count as definition keywords only for files with the extension `ex` or `exs`, in the non-receiver branch of `is_definition`, beside the existing keyword list; the existing keyword list, the receiver branch and the boundary checks stay as they are. (constraint: scoped to Elixir source; tiers, path order and packet schema unchanged) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory, ranked with `max_matches` 1 and with `max_matches` 20, and observes `path:line:column`, the order and `truncated`; column is the 1-based column of the literal. (constraint: line and column information kept exact) (evidence: src/rank.rs; features/steps/rank-go-calls-after-raw-urls__steps.js; contract/README.md) (source: request)
- Preserved behaviours are observed through the same CLI: a public `def` still wins, a `# defp ...` comment stays a comment below a call, `defp dispatch_all` is not a definition for the literal `dispatch`, `defp` in a Go file and `defmodule` in a Python file are not definitions, and the default order stays path order. (constraint: existing keyword and boundary checks preserved) (evidence: src/rank.rs) (source: request)
- Every asynchronous step and hook of the new step file passes `{timeout: -1}` explicitly, including fixture setup and teardown, and the child processes it starts (`cargo build`, the request CLI) have no deadline of their own. Other drivers are untouched. (constraint: no deadlines) (evidence: features/steps/rank-go-calls-after-raw-urls__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed all 11 acceptance scenarios, the unchanged tree failed 5 of them, and each of 5 wrong variants failed the scenario named for it. (evidence: src/rank.rs) (assumption: results came from a scratch copy run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: a `defp` line outranks an earlier call with `max_matches` 1 and is listed first without truncation, in `.ex` and `.exs` files (scenarios 1, 2, 5).
- Addressed: a `defmodule` line outranks an earlier `alias` reference with `max_matches` 1 and is listed first without truncation (scenarios 3, 4).
- Preserved: public `def`, comments, the identifier boundary, other languages and the default path order (scenarios 6 to 11); the existing unit and golden tests stay as they are.
- Not wanted and not added: comments, fallbacks, options.

## Tests
- `defp` and `defmodule` are definitions in Elixir files and nowhere else, with the existing keywords and boundaries unchanged: add Elixir cases to the definition unit test in `src/rank.rs` (unit)
- The ranked order of real searches over small fixtures, capped and uncapped, for a private function and a module, plus the preserved behaviours and the default order: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`, `src/rank.rs` unit tests) (existing)

## Feasibility
- none
