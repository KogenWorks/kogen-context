# Rank Lua block comment lines as comments

Slug: rank-lua-block-comments-v2
Model: not applicable — ranking classifies each matching line from its own text, its file extension and the scan state carried from the preceding lines, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-lua-block-comments-v2/acceptance.feature
- features/steps/rank-lua-block-comments-v2__steps.js

`scan_line` in `src/rank.rs` carries block-comment state only for `/* ... */`, so a ranked search treats a line inside a Lua `--[[ ... ]]` multi-line block comment as live code. This replaces the held item `rank-lua-block-comments` (`fa0948fd`), whose attempt `61dc6406-045b-428e-a84b-88f4095c6ea7` ended with `kogen_outcome: no_progress` and the first error `failed: A match inside a Lua block comment ranks after a test call (line 27)`, because it also covered `--[=[ ... ]=]` levels and string literals in a single pass. This Intent covers only the basic `--[[ ... ]]` form.

Evidence on commit `d4ccaaab`: `cargo run --quiet -- request` (`operation: "search"`, `literal: "target_fn"`, `order: "ranked"`, `limits: {"max_matches": 1}`) on `a.lua` (`--[[`, `  target_fn()`, `]]`) and `z_test.lua` (`target_fn()`) returns `a.lua:2` instead of `z_test.lua:1`.

A ranked search (`kogen-context request` with `"order":"ranked"`) in `.lua` files classifies every line from a `--[[` opener, outside a string, up to the closing `]]` as `LineKind::Comment` (tier 5), including the opener line from the opener onward. A line after the closing `]]` is classified as before. In a capped ranked search (`max_matches: 1`), for `a.lua` whose lines are `--[[`, `  target_fn()` and `]]` and `z_test.lua` whose line 1 is `target_fn()`, a search for the literal `target_fn` returns `z_test.lua:1` when ranked, while `"order": "path"` keeps bytewise path order and returns `a.lua:2`. The `--[[` opener means nothing outside `.lua` files, including in the other `--` comment extensions `sql` and `hs`.

Rust unit tests in `src/rank.rs` cover the Lua block comment state, its opener line, its close and the non-Lua extension. Unchanged: `--[=[ ... ]=]` bracketed levels, every other extension, the tiers, truncation, line numbers, column offsets, the default path order and the version 1 request and packet schemas; `.kogen/project.yaml`. Nothing is removed from the product, and no setting, option, fallback or code comment is added. Every check in `.kogen/project.yaml` (`format`, `clippy`, `test`, `build`) passes.

## Decisions
- The scan state in `src/rank.rs` gains one Lua block-comment state that is entered at `--[[` in `lua` files (outside a quoted string, before the `--` line-comment marker is tested) and left at the next `]]`; a line that ends inside it, or whose text before the match is inside it, is a comment. (constraint: scoped to `lua`; `sql` and `hs` unchanged; edit lands in src/rank.rs, not only in a test) (evidence: src/rank.rs) (source: request)
- Only the basic `--[[ ... ]]` form is covered; `--[=[ ... ]=]` levels are not part of this Intent and nothing asserts their behaviour either way. (constraint: no bracket-level handling added) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory with `max_matches` 1, ranked and in path order, and observes `path:line:column` and `truncated`; the column is the 1-based column of the literal. Scenarios cover the evidence case, a match on the opener line, a call after the close, an opener inside a string and an `.sql` file. (constraint: line numbers and column offsets kept exact; path order unchanged) (evidence: src/rank.rs; features/steps/rank-elixir-defdelegate-defprotocol-v2__steps.js; contract/README.md) (source: request)
- The new step file passes `{timeout: -1}` explicitly to every asynchronous step and hook, and the child processes it starts have no deadline of their own, following the sibling step files. (constraint: no deadlines) (evidence: features/steps/rank-elixir-defdelegate-defprotocol-v2__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed the five scenarios of the feature, `cargo test --locked --offline --bin kogen-context rank` (13 passed) and `cargo clippy --locked --offline --all-targets -- -D warnings`; the shaper did not run the whole suite there. (evidence: src/rank.rs) (assumption: results came from a scratch run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: lines inside a Lua `--[[ ... ]]` block comment are comments, so a test call outranks a match inside one when ranked with `max_matches: 1` while `"order": "path"` still selects `a.lua:2`; unit tests in `src/rank.rs` cover the block comment state and capped ranked ordering; the checks in `.kogen/project.yaml` stay green.
- Superseded: held item `rank-lua-block-comments` (`fa0948fd`, attempt `61dc6406-045b-428e-a84b-88f4095c6ea7`, `kogen_outcome: no_progress`), narrowed here to the basic form.
- Preserved: `--[=[` levels (not covered), `sql` and `hs` behaviour, other extensions, tiers, truncation, columns and the packet contract.
- Not wanted and not added: comments, fallbacks, options, schema or version changes, and no extra files beyond the Intent's own.

## Tests
- Lua `--[[ ... ]]` block comment state, opener line, close and non-Lua extension: extend the comment unit test in `src/rank.rs` (unit)
- Capped ranked order versus path order of real searches in `.lua` files, a call after the close, an opener in a string and an `.sql` file: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`) (existing)

## Feasibility
- none
