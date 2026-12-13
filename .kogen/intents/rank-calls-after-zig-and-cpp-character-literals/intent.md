# Rank calls after Zig and C++ character literals

Slug: rank-calls-after-zig-and-cpp-character-literals
Model: not applicable — ranking classifies each matching line from its own text and the carried comment state, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-calls-after-zig-and-cpp-character-literals/acceptance.feature
- features/steps/rank-calls-after-zig-and-cpp-character-literals__steps.js

A ranked search (`kogen-context request` with version 1, operation `search`, `"order":"ranked"`) over Zig (`.zig`) and C++ (`.cpp`) files reads a double quote inside a character literal as a character, not as the start of a string, as it already does for Go, Rust and C. Today `scan_line` in `src/rank.rs` skips character literals for those three extensions only, so in `if (c == '"' && s == "//") { spin(); }` the quote of `'"'` opens a string and the live call after it is read as a comment, and with `max_matches` 1 the live call is hidden. For `if (c == '"') { // spin();` the real comment is read as code and outranks the test.

Wanted result, for the searched literal `spin` with `a_test.go` containing `package a` and `func TestA() { spin() }`:
- With a live call after the character literal and a string containing `//` (`if (c == '"' and mem.eql(u8, s, "//")) { spin(); }` in `a.zig`, `if (c == '"' && s == "//") { spin(); }` in `a.cpp`), the live call ranks before the test at `max_matches` 1 and 20.
- When only a real `//` comment after the character literal contains `spin` (`if (c == '"') { // spin();`), the test ranks before the comment at `max_matches` 1 and 20.

Unchanged: path order, first-occurrence semantics, exact match membership, `truncated`, the ranking tiers and their order, the existing Go, Rust and C behavior, the other languages, and the version 1 request and packet schemas. Nothing is removed from the product, and no comment, fallback or option is added.

## Decisions
- Zig and C++ are recognised by the extensions `zig` and `cpp`, added to the extensions of `go`, `rs` and `c` whose character literals the scanner skips, with the same rule. (constraint: no new code path, setting or option; Go, Rust and C unchanged) (evidence: src/rank.rs) (assumption: other C++ extensions such as `cc`, `cxx`, `hpp` and `h` keep their present handling because the request names only `a.zig` and `a.cpp`; confirm this is acceptable) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory, ranked with `max_matches` 1 and 20, and observes `path:line:column` in order and `truncated`; the column is the 1-based column of the literal. (constraint: version 1 request through the real CLI) (evidence: features/steps/rank-calls-after-quoted-character__steps.js; src/rank.rs) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` explicitly, including the hooks that run the build and remove the fixture, and the child processes it starts have no timeout option. The step file is the only acceptance helper and is listed under Acceptance. (constraint: no inherited deadlines on asynchronous steps and hooks; no child timeouts) (evidence: features/steps/rank-calls-after-quoted-character__steps.js) (source: request)
- The competing test is `a_test.go` with the two lines `package a` and `func TestA() { spin() }`, whose call is at line 2 column 16. (evidence: src/rank.rs) (source: request)
- Zig and C++ are recognised by the extensions zig and cpp, added to the extensions go, rs and c whose character literals the scanner skips, with the same rule. (decision: D1, round 1) (constraint: no new code path, setting or option; Go, Rust and C unchanged) (evidence: src/rank.rs) (assumption: Other C++ extensions (cc, cxx, hpp, h) keep present handling because the request names only a.zig and a.cpp.) (source: request)
- Acceptance runs the built kogen-context request over local fixtures ranked with max_matches 1 and 20 and observes path:line:column order and truncated. (decision: D2, round 1) (evidence: features/steps/rank-calls-after-quoted-character__steps.js; src/rank.rs) (source: request)
- Every step definition and hook of the new step file passes timeout -1 and child processes have no timeout option; the step file is the only helper and is listed under Acceptance. (decision: D3, round 1) (evidence: features/steps/rank-calls-after-quoted-character__steps.js) (source: request)
- The competing test is a_test.go with lines package a and func TestA() { spin() }, call at line 2 column 16. (decision: D4, round 1) (evidence: src/rank.rs) (source: request)

## Source comparison
- Addressed: live call after `'"'` and a string containing `//` ranks before the test in Zig and C++ at `max_matches` 1 and 20 (scenarios 1 and 2).
- Addressed: a real `//` comment after `'"'` ranks after the test in Zig and C++ at `max_matches` 1 and 20 (scenarios 3 and 4).
- Preserved: path order, first-occurrence semantics, and the Go, Rust and C behavior covered by `.kogen/intents/rank-calls-after-quoted-character/acceptance.feature` and the `src/rank.rs` unit tests.
- Not wanted and not added: comments, fallbacks, options, further behavior.

## Tests
- A `"` inside a Zig or C++ character literal does not open a string, and comment state after it is read correctly: add `zig` and `cpp` cases beside the Go, Rust and C character-literal cases in the line-classification unit tests in `src/rank.rs` (unit)
- The ranked order of real searches over the reported Zig and C++ fixtures at `max_matches` 1 and 20 for a live call and a real comment: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the Go, Rust and C literal handling, the packet schema and the ranking goldens stay as they are: the existing `cargo test --locked --offline` suite and `.kogen/intents/rank-calls-after-quoted-character/acceptance.feature` (existing)

## Feasibility
- none
