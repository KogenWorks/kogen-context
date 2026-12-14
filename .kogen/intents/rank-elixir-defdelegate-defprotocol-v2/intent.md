# Rank Elixir defdelegate and defprotocol lines

Slug: rank-elixir-defdelegate-defprotocol-v2
Model: not applicable — ranking classifies each matching line from its own text and file extension, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-elixir-defdelegate-defprotocol-v2/acceptance.feature
- features/steps/rank-elixir-defdelegate-defprotocol-v2__steps.js

`is_definition` in `src/rank.rs` (`src/rank.rs:463-468`) matches only the Elixir keywords `defp`, `defmodule`, `defmacro`, `defmacrop`, `defguard` and `defguardp`, so a ranked search ranks calls ahead of `defdelegate` and `defprotocol` lines. This replaces the earlier held item `rank-elixir-protocol-and-delegate-defs`, whose attempts failed with `failed: defdelegate in an ex file outranks an earlier call and path order stays (line 9)` because only a test file was edited instead of `src/rank.rs`.

A ranked search (`kogen-context request` with `"order":"ranked"`) in `.ex` and `.exs` source treats a line that declares with `defdelegate` or `defprotocol` as a definition (tier 0, `LineKind::Definition`), as the six existing keywords already are. In a capped ranked search (`max_matches: 1`), for an `app.ex` or `app.exs` whose line 1 is `# spin`, line 2 is `spin(1)` and line 3 is `defdelegate spin(arg)` (or `defprotocol spin(arg)`), a search for the literal `spin` returns line 3 when ranked, while `"order": "path"` keeps bytewise path order and returns line 1. The fix is the Elixir-only keyword condition of `is_definition` in `src/rank.rs`; a change to a test alone leaves the CLI wrong, so the production edit in `src/rank.rs` is required, and the unit test in `src/rank.rs` that lists the Elixir keywords gains `defdelegate` and `defprotocol` for `ex` and `exs`.

Unchanged: the six existing Elixir keywords and the boundary checks (the keyword stands alone and the literal is not followed by an identifier character), so `defdelegatex` or `defprotocol spin_all` are not definitions; every other extension, so the two keywords are not definitions outside `ex` and `exs`; the shared keyword table; truncation, line numbers, column offsets, the tiers, the default path order and the version 1 request and packet schemas; `.kogen/project.yaml`. Nothing is removed from the product, and no setting, option, fallback or code comment is added. Every check in `.kogen/project.yaml` (`format`, `clippy`, `test`, `build`) passes.

## Decisions
- `defdelegate` and `defprotocol` join the existing Elixir-only (`ex`, `exs`) keyword condition of `is_definition`; the shared `DEFINITION_KEYWORDS` table, the receiver branch and the boundary checks are not changed. (constraint: scoped to Elixir source; tiers, path order and packet schema unchanged; edit lands in src/rank.rs, not only in a test) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory with `max_matches` 1, ranked and in path order, and observes `path:line:column` and `truncated`; the column is the 1-based column of the literal. (constraint: line numbers and column offsets kept exact) (evidence: src/rank.rs; features/steps/rank-elixir-macro-and-guard-definitions__steps.js; contract/README.md) (source: request)
- Retained and excluded behaviour is observed through the same CLI: `defp` still wins in `ex` files, `defdelegatex` and `defprotocol spin_all` are not definitions for the literal `spin`, and the two keywords in `go` and `py` files are not definitions. (constraint: existing keyword and boundary checks preserved; other extensions untouched) (evidence: src/rank.rs) (source: request)
- The new step file passes `{timeout: -1}` explicitly to every asynchronous step and hook, and the child processes it starts have no deadline of their own, following the sibling Elixir step file. (constraint: no deadlines) (evidence: features/steps/rank-elixir-macro-and-guard-definitions__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed `cargo test --locked --offline --bin kogen-context rank` (13 passed) and `rustfmt --check` on `src/rank.rs`; the shaper did not run the acceptance suite there. (evidence: src/rank.rs) (assumption: results came from a scratch run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: `defdelegate` and `defprotocol` lines outrank an earlier call in `.ex` and `.exs` files when ranked with `max_matches: 1`, while `"order": "path"` still selects line 1 in bytewise path order; the unit test in `src/rank.rs` covers both keywords in both extensions; the checks in `.kogen/project.yaml` stay green.
- Superseded: held item `rank-elixir-protocol-and-delegate-defs`, whose failure `failed: defdelegate in an ex file outranks an earlier call and path order stays (line 9)` is covered by the same-named acceptance scenario here, now requiring the `src/rank.rs` edit (`src/rank.rs:463-468`).
- Preserved: the six existing Elixir keywords, identifier boundaries, other extensions, the shared keyword table, truncation, columns and the packet contract.
- Not wanted and not added: comments, fallbacks, options, schema or version changes, and no extra files beyond the Intent's own.

## Tests
- `defdelegate` and `defprotocol` are definitions in `ex` and `exs` files and nowhere else, with the existing keywords and boundaries unchanged: extend the Elixir keyword cases of the definition unit test in `src/rank.rs` (unit)
- Ranked versus path order of real searches with `max_matches` 1 for each keyword in `ex` and `exs`, plus `defp`, longer tokens and other extensions: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`) (existing)

## Feasibility
- none
