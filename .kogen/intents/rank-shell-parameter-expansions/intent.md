# Rank shell parameter expansions as code

Slug: rank-shell-parameter-expansions
Model: not applicable — ranking classifies each matching line from its own text, with no lifecycle or interacting state worth modelling
Acceptance:
- .kogen/intents/rank-shell-parameter-expansions/acceptance.feature
- features/steps/rank-shell-parameter-expansions__steps.js

A ranked search (`kogen-context request` with version 1, operation `search`, `"order":"ranked"`) over shell files reads a `#` that belongs to a parameter expansion as text, not as a comment. Today, in `src/rank.rs`, a `#` outside quotes before the literal makes the line a comment for every file extension that uses `#` comments. So for `lib/mac-env.sh` with `v=${t#*/}; link_tool "$v"` and `tests/mac_env_test.sh` with `link_tool foo`, the search for `link_tool` ranks the source line as a comment below the test, and only the test is returned at `max_matches` 1.

Wanted result, for files with extension `sh`, `bash` and `zsh`:
- With the source line `v=${t#*/}; link_tool "$v"`, `v=${t##*/}; link_tool "$v"` or `n=$#; link_tool "$n"`, the source line ranks first at `max_matches` 1 (`truncated` true) and at 20, where both matches are kept, source first, then the test (`truncated` false).
- A quoted `#` before the command (`echo "#" " #"; link_tool "$v"`) also leaves the source line first.
- A real comment, `# link_tool` or `echo hi # link_tool`, still ranks the test first.

Unchanged: the default path order, exact match membership, `truncated`, the ranking tiers and their order, the comment handling of every other language (a `#` after a word in a Ruby file is still a comment), and the version 1 request and packet schemas. Nothing is removed from the product, and no setting, option, fallback or code comment is added.

## Decisions
- In shell files (`sh`, `bash`, `zsh`) a `#` outside quotes starts a comment only at the start of the text or right after a blank, `;`, `&`, `|`, `(` or `)`; a `#` that follows any other character (as in `${t#*/}`, `${t##*/}` and `$#`) is text. (decision: D1, round 1) (constraint: ranking tiers, path order and packet schema unchanged) (evidence: src/rank.rs) (assumption: the delimiter set blank, `;`, `&`, `|`, `(`, `)` is the intended set of characters after which a shell `#` begins a comment; confirm this is acceptable) (source: request)
- Only the extensions `sh`, `bash` and `zsh` get the shell rule; Python, Ruby, Perl, R, Julia, Elixir, Nim, fish, PowerShell and PHP keep their present comment handling. (decision: D2, round 1) (constraint: other languages unchanged) (evidence: src/rank.rs) (assumption: fish and PowerShell are left unchanged because the request names only shell loader syntax; confirm this is acceptable) (source: request)
- Quote tracking before the literal is unchanged, so a quoted `#` stays text. (decision: D3, round 1) (constraint: quoted hash before the command leaves source first) (evidence: src/rank.rs) (source: request)
- Acceptance runs the built `kogen-context request` over small local fixtures in a temporary directory, ranked with `max_matches` 1 and 20 and in the default order, and observes `path:line:column`, the order and `truncated`; column is the 1-based column of the literal. (decision: D4, round 1) (constraint: version 1 request through the real CLI) (evidence: src/rank.rs; features/steps/rank-multiline-literal-comments__steps.js) (source: request)
- Every step definition and hook of the new step file passes `{timeout: -1}` explicitly, and the child processes it starts have no deadline of their own; other drivers are untouched. (decision: D5, round 1) (constraint: no inherited deadlines for the new steps and hooks) (evidence: features/steps/rank-multiline-literal-comments__steps.js; features/steps/README.md) (source: request)
- A scratch copy of the correct change passed all 8 acceptance scenarios, the unchanged tree failed 3 of the 8 (the three expansion scenarios), and each of 7 wrong variants failed the scenario named for it. (decision: D6, round 1) (evidence: src/rank.rs) (assumption: results came from a scratch copy run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: `${t#*/}`, `${t##*/}` and `$#` before the command rank the source first at `max_matches` 1 and 20, with both matches kept in order at 20 and `truncated` true at 1 (scenarios 1 to 3).
- Addressed: a quoted `#` before the command leaves the source first (scenario 4); a real whole-line or trailing comment ranks the test first (scenarios 5 and 6).
- Preserved: other languages (Ruby, scenario 7) and the default path order (scenario 8); the existing ranking, corpus and golden tests stay as they are, including the v1 packet.
- Not wanted and not added: comments, fallbacks, options.

## Tests
- A shell `#` after a word character or `$` is text, a `#` at a word start is a comment, other languages keep their handling: add cases to the line-classification unit tests in `src/rank.rs` (unit)
- The ranked order of real searches over the reported fixtures, capped at 1 and 20, the quoted-hash and real-comment cases, the Ruby control and the default order: the acceptance scenarios run `kogen-context request` (scenario)
- Path ordering, the packet schema, the ranking goldens and the other languages stay as they are: the existing `cargo test --locked --offline` suite (`tests/ranking.rs`, `tests/corpus.rs`, `src/rank.rs` unit tests) (existing)

## Feasibility
- none
