# Rank calls after C-family quote characters

Slug: rank-c-family-calls-after-quote-characters
Model: not applicable — ranking classifies each matching line from its own text and the carried comment state, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-c-family-calls-after-quote-characters/acceptance.feature
- features/steps/rank-c-family-calls-after-quote-characters__steps.js

A ranked search (`kogen-context request`, version 1, operation `search`) reads a double quote inside a character literal as a character, not as the start of a string, in files with the extensions h, hh, hpp, hxx, cc, cxx, java and cs, as it already does for go, rs, c, zig and cpp. Today `scan_line` in `src/rank.rs` skips character literals only for those five extensions, so in `if (c == '"' && s == "//") { spin(); }` the quote of `'"'` opens a string, the live call after it is read as a comment, and with `max_matches` 1 the live call is hidden. With a real `//` comment after the literal (`if (c == '"') { // spin`) the comment must stay a comment.

Unchanged: handling of escapes, ordinary quoted strings and real comments, path order, truncation, line numbers, column offsets, the existing go, rs, c, zig and cpp behavior, the other languages, and the version 1 request and packet schemas. Nothing is removed, and no comment, fallback or option is added.

## Decisions
- The extensions h, hh, hpp, hxx, cc, cxx, java and cs join go, rs, c, zig and cpp as the extensions whose single-character literals the scanner skips, with the same rule; no other extension, setting or option changes. (constraint: no new code path, setting or option; no unrelated ranking rule) (evidence: src/rank.rs) (source: request)
- For each of the eight extensions the fixture is `app.<ext>` with three lines, `// spin`, `spin` and `if (c == '"' && s == "//") { spin(); }`: searching for `spin` returns line 3 first in ranked order and line 1 first in path order, each at `max_matches` 1. With the third line `if (c == '"') { // spin` the real comment stays a comment, so ranked order lists the bare line 2 before the comment lines 1 and 3. (evidence: src/rank.rs; .kogen/intents/rank-calls-after-zig-and-cpp-character-literals/acceptance.feature) (source: request)
- Acceptance runs the built `kogen-context request` with a version 1 request over a temporary directory, with `order` ranked or path (the values of the schema) and `max_matches` 1 or 20, and observes `path:line:column` in order and `truncated`; the column is the 1-based column of the literal. (constraint: real CLI, current packet contract) (evidence: contract/request.schema.json; features/steps/rank-calls-after-zig-and-cpp-character-literals__steps.js) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` and the child processes it starts have no timeout option; the step file is the only acceptance helper and is listed under Acceptance. (constraint: no child deadlines) (evidence: features/steps/rank-calls-after-zig-and-cpp-character-literals__steps.js) (source: request)
- The .c and .cpp controls stay covered by the existing unit test `character_literals_before_calls_and_comments` and the existing feature `.kogen/intents/rank-calls-after-zig-and-cpp-character-literals/acceptance.feature`, which keep passing unchanged. (evidence: src/rank.rs; .kogen/intents/rank-calls-after-zig-and-cpp-character-literals/acceptance.feature) (source: request)
- The extensions h, hh, hpp, hxx, cc, cxx, java and cs join go, rs, c, zig and cpp as the extensions whose single-character literals scan_line skips, with the same rule. (decision: D1, round 1) (constraint: no new code path, setting or option) (constraint: no unrelated ranking rule) (evidence: src/rank.rs) (assumption: The correct-implementation patch in controls.json was not applied or compiled in this session because scratch disk quota was exhausted; readiness will validate it.) (source: request)
- Acceptance uses three-line app.<ext> fixtures and observes ranked and path order at max_matches 1 and 20 through the real version 1 CLI request; the real comment stays a comment is shown by ranked order 2,1,3. (decision: D2, round 1) (evidence: src/rank.rs; contract/request.schema.json; features/steps/rank-calls-after-zig-and-cpp-character-literals__steps.js) (assumption: Baseline output on app.cs was observed with the existing debug binary (ranked order 2,1,3 expected after fix vs bug order seen); the other extensions were not each run.) (source: request)

## Source comparison
- Addressed: the eight extensions in `src/rank.rs` `scan_line` (scenarios of the feature, one example per extension).
- Addressed: live call ranked line 3 and path order line 1 at `max_matches` 1; real `//` comment after the literal stays a comment.
- Addressed: the CLI schema, version, truncation, line numbers and column offsets stay as they are.
- Not wanted and not added: comments, fallbacks, options, unrelated ranking rules or languages.

## Tests
- A `"` inside a character literal does not open a string for the eight extensions, and comment state after it is read correctly: extend the existing line-classification unit test `character_literals_before_calls_and_comments` in `src/rank.rs` to cover all thirteen extensions (unit)
- Ranked and path order of real searches over the three-line fixtures for each extension at `max_matches` 1 and 20, for a live call and a real comment: the acceptance scenarios run `kogen-context request` (scenario)
- The .c and .cpp controls, path ordering, the packet schema and the ranking goldens stay as they are: the existing `cargo test --locked --offline` suite and the earlier Zig and C++ feature (existing)

## Feasibility
- none
