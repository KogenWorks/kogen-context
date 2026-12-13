# Rank calls after quoted character literals

Slug: rank-calls-after-quoted-character
Model: not applicable — ranking classifies each matching line from its own text and the carried comment state, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-calls-after-quoted-character/acceptance.feature
- features/steps/rank-calls-after-quoted-character__steps.js

A ranked search (`kogen-context request` with version 1, operation `search`, `"order":"ranked"`) over Go, Rust and C files reads a double quote inside a character literal as a character, not as the start of a string. Today `scan_line` in `src/rank.rs` treats the `"` of `'"'` as a string opener, so the text that follows is read in reverse: a live call after `if c == '"' && s == "//" { spin() }` is taken as a comment, while a `// spin()` or a multiline `/* ... spin() ... */` comment after `if c == '"' {` is taken as code.

Wanted result, for the searched literal `spin` with a production file (`prod.go`, `prod.rs` or `prod.c`) and `a_test.go` containing `spin()`:
- With `if c == '"' && s == "//" { spin() }` the live call ranks first, at `max_matches` 1 (`truncated` true) and at 20 (live call, then the test, `truncated` false).
- With `if c == '"' { // spin()` or a multiline block comment after `if c == '"' { /*` the test ranks first at both limits, and the comment follows it at 20.
- Ordinary calls, real comments, escaped character literals (`'\"'`, `'\\'`, `'\''`) and Rust lifetimes (`'a`) keep ranking correctly.

Unchanged: the default path order, exact match membership, `truncated`, the ranking tiers and their order, the comment handling of every other language, and the version 1 request and packet schemas. Nothing is removed from the product, and no setting, option, fallback or code comment is added.

## Decisions
- Character literals are recognised in files with extension `go`, `rs` and `c`: a `'` followed by one character, or by a backslash and the character it escapes and then up to the next `'`, is skipped as a unit; a `'` that does not open such a literal (a Rust lifetime such as `'a`) is ignored as before. The existing Go handling of `'`'` is covered by the same rule. (decision: D1, round 1) (constraint: ranking tiers, path order and packet schema unchanged) (evidence: src/rank.rs) (assumption: only Go, Rust and C, the three languages the request names, get the rule; other languages with character literals such as C++ and Java keep their present handling; confirm this is acceptable) (source: request)
- A block comment that opens after a character literal carries its state to the following lines exactly as one opened elsewhere on the line does. (decision: D2, round 1) (constraint: multiline block comment after the same condition ranks below the test) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory, ranked with `max_matches` 1 and 20, and observes `path:line:column`, the order and `truncated`; column is the 1-based column of the literal. (decision: D3, round 1) (constraint: version 1 request through the real CLI) (evidence: src/rank.rs; features/steps/rank-shell-parameter-expansions__steps.js) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` explicitly, and the child processes it starts have no deadline of their own; other drivers are untouched. (decision: D4, round 1) (constraint: no inherited deadlines for the new steps and hooks) (evidence: features/steps/rank-shell-parameter-expansions__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed all acceptance scenarios, the unchanged tree failed 14 of the 24 scenarios of the first draft, and each of 5 wrong variants failed the scenario named for it. (decision: D5, round 1) (evidence: src/rank.rs) (assumption: results came from a scratch copy run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: `if c == '"' && s == "//" { spin() }` ranks the live call first at `max_matches` 1 and 20 for Go, Rust and C (scenarios 1 to 3).
- Addressed: `if c == '"' { // spin()` and a multiline block comment after `if c == '"' { /*` rank the test first at both limits for Go, Rust and C (scenarios 4 to 9).
- Preserved: escaped character literals, Rust lifetimes, a plain character literal, a real line comment and the existing Go `'`'` handling (remaining scenarios and the existing unit tests).
- Not wanted and not added: comments, fallbacks, options, tier changes.

## Tests
- A `"` inside a Go, Rust or C character literal does not open a string, escaped literals and Rust lifetimes are handled, comment state carries after it: add cases to the line-classification unit tests in `src/rank.rs` (unit)
- The ranked order of real searches over the reported fixtures at `max_matches` 1 and 20 for live calls, line comments and multiline block comments, plus escaped literals, lifetimes, ordinary calls and a real comment: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`, `src/rank.rs` unit tests) (existing)

## Feasibility
- none
