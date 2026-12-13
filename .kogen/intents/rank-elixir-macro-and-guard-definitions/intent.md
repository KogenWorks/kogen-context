# Rank Elixir macro and guard definitions

Slug: rank-elixir-macro-and-guard-definitions
Model: not applicable — ranking classifies each matching line from its own text and file extension, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-elixir-macro-and-guard-definitions/acceptance.feature
- features/steps/rank-elixir-macro-and-guard-definitions__steps.js

A ranked search (`kogen-context request` with `"order":"ranked"`) in Elixir source treats a line that declares a macro or guard with `defmacro`, `defmacrop`, `defguard` or `defguardp` as a definition, as `defp` and `defmodule` already are. For an `app.ex` or `app.exs` whose line 1 is `# spin`, line 2 is `spin(1)` and line 3 is `defmacro spin(arg)`, a search for the literal `spin` with `max_matches` 1 returns line 3 when ranked and line 1 in path order; the same holds for each of the four keywords and for `defp`. The fix is the Elixir-only keyword condition of `is_definition` in `src/rank.rs`; a change to the tests alone leaves the CLI wrong.

Unchanged: `defp`, `defmodule` and the existing keyword list and boundary checks (the keyword stands alone and the literal is not followed by an identifier character), so longer tokens such as `notdefmacro` or `defmacrox` are not definitions; every other extension, so the four keywords are not definitions outside `ex` and `exs`; the shared keyword table; truncation, line numbers, column offsets, the tiers, the default path order and the version 1 request and packet schemas. Nothing is removed from the product, and no setting, option, fallback or code comment is added.

## Decisions
- `defmacro`, `defmacrop`, `defguard` and `defguardp` join `defp` and `defmodule` in the existing Elixir-only (`ex`, `exs`) keyword condition of `is_definition`; the shared `DEFINITION_KEYWORDS` table, the receiver branch and the boundary checks are not changed. (constraint: scoped to Elixir source; tiers, path order and packet schema unchanged) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory with `max_matches` 1, ranked and in path order, and observes `path:line:column` and `truncated`; the column is the 1-based column of the literal. (constraint: line numbers and column offsets kept exact) (evidence: src/rank.rs; features/steps/rank-elixir-defp-and-defmodule__steps.js; contract/README.md) (source: request)
- Retained and excluded behaviour is observed through the same CLI: `defp` and `defmodule` still win in `ex` files, `notdefmacro`, `notdefguardp`, `defmacrox` and `defmacro spin_all` are not definitions for the literal `spin`, and the four keywords in `go`, `py`, `rb` and `js` files are not definitions. (constraint: existing keyword and boundary checks preserved; other extensions untouched) (evidence: src/rank.rs) (source: request)
- Every asynchronous step and hook of the new step file passes `{timeout: -1}` explicitly, including fixture setup and teardown, and the child processes it starts (`cargo build`, the request CLI) have no deadline of their own. Other drivers are untouched. (constraint: no deadlines) (evidence: features/steps/rank-elixir-defp-and-defmodule__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change returned line 3 (columns 10 and 11) for ranked `defmacro`/`defguardp` fixtures, line 1 column 3 in path order, and line 2 for `notdefmacro`, `defmacro spin_all` and a `.go` file; the shaper did not run the whole acceptance suite in the scratch copy. (evidence: src/rank.rs) (assumption: results came from a scratch CLI run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: `defmacro`, `defmacrop`, `defguard` and `defguardp` lines outrank an earlier call in `.ex` and `.exs` files when ranked with `max_matches` 1, while path order still selects line 1.
- Preserved: `defp` and `defmodule` in `.ex` files, the identifier boundaries, other extensions, the shared keyword table, truncation, columns and the packet contract.
- Not wanted and not added: comments, fallbacks, options, schema or version changes.

## Tests
- The four keywords are definitions in `ex` and `exs` files and nowhere else, with `defp`, `defmodule` and the boundaries unchanged: extend the Elixir keyword cases of the definition unit test in `src/rank.rs` (unit)
- Ranked versus path order of real searches with `max_matches` 1 for each keyword and `defp`, plus longer tokens and other extensions: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`) (existing)

## Feasibility
- none
