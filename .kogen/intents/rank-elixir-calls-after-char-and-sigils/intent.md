# Rank Elixir calls after char literals and sigils

Slug: rank-elixir-calls-after-char-and-sigils
Model: not applicable — ranking classifies each matching line from its own text, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-elixir-calls-after-char-and-sigils/acceptance.feature
- features/steps/rank-elixir-calls-after-char-and-sigils__steps.js

A ranked search (`kogen-context request`, version 1, operation `search`, `"order":"ranked"`) over Elixir files (`.ex` and `.exs`) must not read a `#` that sits inside an Elixir `?` character literal or a closed single-line sigil as the start of a comment. Today `has_marker_outside_string` in `src/rank.rs` knows only `"` and `'` strings, so `?#`, `?"`, `?'` and sigils such as `~r/#/` or `~s(#)` hide a later live call as a comment.

Wanted: in `.ex` and `.exs` files, before a `#` is taken as a comment marker, the scanner skips
- a `?` character literal: `?` followed by one character (including `#`, `"` and `'`), or by a backslash and the character that the backslash escapes (`?\#`, `?\"`); a `?` right after a letter, digit or underscore (as in `match?`) is part of a name, not a literal;
- a closed sigil on the line: `~`, an ASCII letter, an opening delimiter `/`, `|`, `"`, `'`, `(`, `[`, `{` or `<`, and the matching closing delimiter (the same character, or `)`, `]`, `}`, `>`), where a backslash escapes the next character. A sigil that is not closed on the line is not skipped.

A real `#` comment outside strings, `?` literals and sigils, including one after a closed sigil or `?` literal, stays a comment. Other languages with `#` comments (Ruby, Perl, shell, Python and the rest) stay as they are, and so do path order, first-occurrence semantics, match membership, `truncated`, the ranking tiers and the version 1 request and packet schemas. Nothing is removed from the product, and no comment, fallback or option is added.

## Decisions
- Only `.ex` and `.exs` get the new literal handling, through the existing hash-comment scan in `src/rank.rs`, with the Elixir test passed in beside the existing shell test and no setting or option. (constraint: other `#`-comment languages unchanged; no new option, fallback or comment) (evidence: src/rank.rs) (source: request)
- A `?` that directly follows a letter, digit or underscore is not a character literal, so function names ending in `?` do not swallow the next character. (constraint: `?` after an identifier character is ordinary text) (evidence: src/rank.rs) (assumption: The request lists `?#`, `?"`, `?'` and escaped `?\...` as literals and does not mention names ending in `?`; confirm that a `?` right after an identifier character stays ordinary text.) (source: request)
- A sigil is closed by the first unescaped matching closing delimiter on the same line, with no nesting of paired delimiters and no multi-line or heredoc handling; an unclosed sigil falls back to the existing string and comment scanning. (constraint: single-line sigils only, as requested) (evidence: src/rank.rs) (assumption: Nested paired delimiters inside one sigil are not required by the request; confirm.) (source: request)
- Acceptance runs the built `kogen-context request` over small fixtures in a temporary directory, ranked and path order with `max_matches` 1, and observes `path:line` in order and `truncated`. Each fixture has `# spin` on line 1, `spin` on line 2 and the case line on line 3, in `a.ex` and `a.exs`; non-Elixir examples use `a.rb` and `a.pl`. (constraint: version 1 request through the real CLI; packet schema unchanged) (evidence: features/steps/rank-elixir-macro-and-guard-definitions__steps.js; .kogen/intents/rank-elixir-macro-and-guard-definitions/acceptance.feature) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` explicitly, including the hooks that build the binary and remove the fixture, and the child processes it starts have no timeout option. The step file is the only acceptance helper and other drivers are untouched. (constraint: no inherited deadlines on asynchronous steps and hooks; no child-process deadlines; unrelated drivers preserved) (evidence: features/steps/rank-elixir-macro-and-guard-definitions__steps.js; .kogen/intents/rank-calls-after-zig-and-cpp-character-literals/intent.md) (source: request)
- Only .ex and .exs get the new literal handling, through the existing hash-comment scan in src/rank.rs, with the Elixir test passed in beside the existing shell test and no setting or option. (decision: D1, round 1) (constraint: other #-comment languages unchanged) (constraint: no new option, fallback or comment) (evidence: src/rank.rs) (assumption: A scratch copy with the implementation passed the unit tests and the 48 acceptance scenarios; that command output is not a repository file.) (source: request)
- A ? that directly follows a letter, digit or underscore is not a character literal. (decision: D2, round 1) (constraint: ? after an identifier character is ordinary text) (evidence: src/rank.rs) (assumption: The request does not mention names ending in ?; confirm this reading.) (source: request)
- A sigil is closed by the first unescaped matching closing delimiter on the same line, with no nesting and no multi-line handling; an unclosed sigil falls back to existing scanning. (decision: D3, round 1) (constraint: single-line sigils only) (evidence: src/rank.rs) (assumption: Nested paired delimiters are not required by the request; confirm.) (source: request)
- Acceptance runs the built kogen-context request over small fixtures, ranked and path order with max_matches 1, observing path:line and truncated, in a.ex, a.exs, a.rb and a.pl. (decision: D4, round 1) (constraint: version 1 request through the real CLI) (constraint: packet schema unchanged) (evidence: features/steps/rank-elixir-macro-and-guard-definitions__steps.js; .kogen/intents/rank-elixir-macro-and-guard-definitions/acceptance.feature) (source: request)
- Every step definition and hook of the new step file passes {timeout: -1} and child processes have no timeout option; the step file is the only helper. (decision: D5, round 1) (constraint: no inherited deadlines on asynchronous steps and hooks) (constraint: no child-process deadlines) (constraint: unrelated drivers preserved) (evidence: features/steps/rank-elixir-macro-and-guard-definitions__steps.js; .kogen/intents/rank-calls-after-zig-and-cpp-character-literals/intent.md) (source: request)

## Source comparison
- Addressed: `?#`, `?"`, `?'` and escaped `?\...` literals and the closed single-line sigils with delimiters `/`, `|`, `"`, `'`, `(`, `[`, `{`, `<` no longer start a comment in `.ex` and `.exs` (scenario outline 1 and the new unit test in `src/rank.rs`).
- Addressed: with `# spin` on line 1, `spin` on line 2 and the case on line 3, a ranked search with `max_matches` 1 returns line 3 and a path-order search returns line 1 (scenario outline 1).
- Addressed: real `#` comments, including after a closed sigil or `?` literal, remain comments (scenario outline 2); Ruby and Perl keep the present reading (scenario outline 3).
- Addressed: new step file with `{timeout: -1}` on every step and hook and no child-process deadline.
- Preserved: path order, packet schema, other languages and the existing ranking goldens, covered by the existing `cargo test --locked --offline` suite.
- Not wanted and not added: comments, fallbacks, options, further behavior.

## Tests
- `?` character literals and closed single-line sigils in `.ex` and `.exs` do not start a comment, real comments after them still do, and `?` after an identifier character and unclosed sigils behave as before: add a unit test beside the character-literal tests in `src/rank.rs` (unit)
- Other `#`-comment languages keep reading `#` after `?` and `~` as a comment: same unit test for `rb`, `pl` and `r` (unit)
- Ranked order is line 3 and path order is line 1 for the reported Elixir fixtures in `.ex` and `.exs`, real comments stay comments, and Ruby and Perl are unchanged: the acceptance scenario outlines run `kogen-context request` (scenario)
- Path ordering, other languages, the packet schema and the ranking goldens stay as they are: the existing `cargo test --locked --offline` suite (existing)

## Feasibility
- none
