# Rank multi-line literals past comment markers

Slug: rank-multiline-literal-comments
Model: not applicable — ranking classifies each matching line from its text and the literal state carried over earlier lines, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-multiline-literal-comments/acceptance.feature
- features/steps/rank-multiline-literal-comments__steps.js

A ranked search (`kogen-context request` with version 1, operation `search`, `"order":"ranked"`) for `spin` ranks a matching line inside a Rust raw string or a JavaScript or TypeScript template string that opened on an earlier line as string text, not as a comment. In `src/rank.rs` the line scanner carries block-comment and Go raw-string state between lines but drops the opening delimiter of a Rust raw string or a template string at the end of its line, so a `//` on a later line of the same literal is read as a comment, and a `//` after the closing delimiter of such a literal on the same line is read as text inside a quote.

Wanted result, in production ranking in `src/rank.rs` for files with extension `rs`, `js`, `mjs`, `cjs`, `jsx`, `ts`, `mts`, `cts` and `tsx`:
- With the lines `// spin`, ``const S: &str = r#"a`` and `b // spin"#;` in `a.rs` (or, in `a.js` and `a.ts`, `// spin`, a line `const s = ` followed by an opening backtick and `a`, and a line `b // spin` followed by a closing backtick and a semicolon), the literal `spin` returns lines 3 then 1 with `max_matches` 20 and only line 3 with `max_matches` 1.
- With the second `// spin` moved after the closing delimiter and semicolon on line 3 and a fourth line `let a = spin;`, line 4 ranks first at `max_matches` 1 and at 20, because a real comment after the closing delimiter is a comment and the live code line is not.
- An ordinary single-line literal containing `// spin` still outranks a leading `// spin` comment.

Unchanged: the default path order, exact match membership, `truncated`, the ranking tiers and their order, the handling of every other language, the existing Go raw-string and Python triple-quoted-string multi-line behaviour, and the version 1 request and packet schemas. No interpolation parsing is required. Nothing is removed from the product, and no setting, option, fallback or code comment is added.

## Decisions
- The scan state carried from one line to the next also records an open Rust raw string (with its number of `#`) and an open JavaScript-family template string, beside the block-comment and Go raw-string state it already carries; a line inside such a literal is string text, and the line that closes it is classified from the text after the closing delimiter, so a real `//` comment after it stays a comment. (decision: D1, round 1) (constraint: ranking tiers, path order and packet schema unchanged) (evidence: src/rank.rs) (source: request)
- A line inside a carried Rust raw string or template string that starts with `*` is string text, not a block-comment continuation line, as already holds for a Go raw string. (decision: D2, round 1) (constraint: other languages and existing Go and Python multi-line behaviour unchanged) (evidence: src/rank.rs) (source: request)
- Only open Rust raw strings and open template strings are carried: ordinary double-quoted and single-quoted strings keep their per-line handling, and a literal's contents are not parsed for interpolation. (decision: D3, round 1) (constraint: no interpolation parsing; nothing beyond the requested outcomes) (evidence: src/rank.rs) (assumption: carrying only raw strings and template strings, not ordinary multi-line strings, is the intended scope; confirm this is acceptable) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory for `a.rs`, `a.js` and `a.ts`, ranked with `max_matches` 1 and 20, and observes `path:line:column`, the order and `truncated`; column is the 1-based column of the literal. (decision: D4, round 1) (constraint: line and column information kept exact) (evidence: src/rank.rs; features/steps/rank-elixir-defp-and-defmodule__steps.js) (source: request)
- Preserved behaviours are observed through the same CLI: a single-line literal containing `// spin` outranks a leading comment in each of the three languages, the default order stays path then line, and the multi-line Go raw string and Python triple-quoted string fixtures still return line 3 first. (decision: D5, round 1) (constraint: existing Go and Python multi-line controls and default path order preserved) (evidence: src/rank.rs) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` explicitly, including fixture setup and teardown, and the child processes it starts (`cargo build`, the request CLI) have no deadline of their own; other drivers are untouched. (decision: D6, round 1) (constraint: no inherited deadlines for the new steps and hooks) (evidence: features/steps/rank-elixir-defp-and-defmodule__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed all 13 acceptance scenarios and the existing `cargo test --locked --offline` suite, the unchanged tree failed 7 of the 13, and each of 6 wrong variants failed the scenario named for it. (decision: D7, round 1) (evidence: src/rank.rs) (assumption: results came from a scratch copy run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: a comment marker inside a multi-line Rust raw string, JavaScript template string and TypeScript template string is text, so line 3 ranks first at `max_matches` 1 and ahead of line 1 at 20 (scenarios 1 to 3).
- Addressed: a real comment after the closing delimiter ranks below the live `let a = spin;` line at both caps in all three languages (scenarios 4 to 6).
- Addressed: a single-line literal containing `// spin` still outranks the leading comment (scenarios 7 to 9); a line starting with `*` inside a template string is text (scenario 10).
- Preserved: default path order (scenario 11), and the Go and Python multi-line controls (scenarios 12, 13); the existing unit, golden and ranking tests stay as they are.
- Not wanted and not added: comments, fallbacks, options, interpolation parsing.

## Tests
- A Rust raw string and a JavaScript-family template string opened on an earlier line are string text, and a comment after the closing delimiter is a comment: add cases for the carried state to the line-scan unit tests in `src/rank.rs` (unit)
- The ranked order of real searches over the reported fixtures in `a.rs`, `a.js` and `a.ts`, capped and uncapped, with the comment after the closing delimiter, a single-line literal, a leading asterisk line, the default order and the Go and Python controls: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`, `src/rank.rs` unit tests) (existing)

## Feasibility
- none
