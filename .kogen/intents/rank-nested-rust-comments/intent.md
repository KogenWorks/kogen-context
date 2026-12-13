# Rank nested Rust block comments as comments

Slug: rank-nested-rust-comments
Model: not applicable — ranking classifies each matching line from its own text and the carried comment state, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-nested-rust-comments/acceptance.feature
- features/steps/rank-nested-rust-comments__steps.js

A ranked search (`kogen-context request` with version 1, operation `search`, `"order":"ranked"`) over Rust files reads block comments as Rust does: they nest. Today `scan_line` in `src/rank.rs` ends the outer comment at the first `*/`, so a call after an inner close but before the outer close, such as `spin();` in `fn caller() { /* outer /* inner */ spin(); */ }`, is ranked as live code and outranks the test; the same happens when the nested comment spans distinct lines or has three levels with two closes before `spin();`.

Wanted result, for the searched literal `spin` with `a.rs` and `a_test.go` (`package a` and `func TestA() { spin() }`):
- A call inside a nested block comment (one line, distinct lines, three levels) is a comment: the test ranks first at `max_matches` 1 (`truncated` true) and at 20 (test, then the comment line, `truncated` false).
- A call after the outer close stays live: it ranks first at both limits, followed by the test at 20.

Unchanged: the default path order, Rust raw strings, ordinary line and block comments, Go and C block comments ending at the first close, exact match membership, `truncated`, the ranking tiers and their order, and the version 1 request and packet schemas. Nothing is removed from the product, and no setting, option, fallback or code comment is added.

## Decisions
- Block comments nest in files with extension `rs` only: a `/*` inside a Rust block comment deepens it by one, each `*/` closes one level, and the comment ends at the close of the outermost level; the depth is carried from line to line. Go, C and every other language keep ending a block comment at the first `*/`. (decision: D1, round 1) (constraint: Go and C first-close behavior unchanged; ranking tiers, path order and packet schema unchanged) (evidence: src/rank.rs) (source: request)
- The carried scan state holds the depth of the block comment, so that unit tests of `scan_line` that name the single-level block state are updated to the depth form. (decision: D2, round 1) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory, ranked with `max_matches` 1 and 20 and once in the default order, and observes `path:line:column`, the order and `truncated`; column is the 1-based column of the literal. Existing fixtures and goldens are neither reformatted nor rewritten. (decision: D3, round 1) (constraint: version 1 request through the real CLI) (evidence: src/rank.rs; features/steps/rank-calls-after-quoted-character__steps.js) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` explicitly, and the child processes it starts have no deadline of their own; other drivers are untouched. (decision: D4, round 1) (constraint: no inherited deadlines for the new steps and hooks) (evidence: features/steps/rank-calls-after-quoted-character__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed all 12 scenarios, the unchanged tree failed 4 of them, rustc accepted each Rust fixture with `fn spin() {}` prepended, and each of 4 wrong variants failed the scenario named for it. (decision: D5, round 1) (evidence: src/rank.rs) (assumption: results came from a scratch copy run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: `fn caller() { /* outer /* inner */ spin(); */ }` ranks the test first at `max_matches` 1 and 20 (scenario 1); nested block on distinct lines with `spin();` after the inner close (scenario 2); three-level comment with two closes before `spin();` (scenario 3).
- Addressed: the call after the outer close remains live, on one line, on its own line and at three levels (scenarios 4 to 6).
- Preserved: Go and C first-close behavior, an ordinary block comment, a line comment, a Rust raw string containing `/*`, and path ordering (scenarios 7 to 12) together with the existing unit and golden tests.
- Not wanted and not added: comments, fallbacks, options, tier changes, fixture reformatting, golden rewrites.

## Tests
- Rust block comments nest and the depth carries across lines, other languages keep first-close handling: add cases to the block-state unit tests in `src/rank.rs` (unit)
- The ranked order of real searches over the reported fixtures at `max_matches` 1 and 20 for nested comments, live calls after the outer close, Go and C first-close, ordinary comments, a raw string, and the default path order: the acceptance scenarios run `kogen-context request` (scenario)
- The ranking tiers, goldens, packet schema and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`, `src/rank.rs` unit tests) (existing)

## Feasibility
- none
