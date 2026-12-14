# Reject non-name entries in reftable lists

Slug: context-reftable-list-path-guard-v2
Model: not applicable — validation is local to the list and changes no persistent state or lifecycle.
Acceptance:
- .kogen/intents/context-reftable-list-path-guard-v2/acceptance.feature
- features/steps/context-reftable-list-path-guard-v2__steps.js
- features/steps/context-reftable-list-path-guard-v2__driver/head.rs

`Stack::open` currently uses each trimmed nonblank entry in `reftable/tables.list` as a path without validating it. An invalid entry invalidates the entire stack, so `git::read_head(&git_dir)` returns `None` even when the named path points to a real table or other entries could resolve `HEAD`. This is a rule for list entries, not a change to symlink handling. (evidence: src/index/reftable.rs; src/index/git.rs)

## Decisions
- `Stack::open` in `src/index/reftable.rs` rejects any non-empty line in `tables.list` that is not a single normal path component, returning `None`. Apply the rule after trimming and ignore blank lines. Reject slash and backslash separators, absolute paths and the two directory-marker entries; dots within a plain filename are allowed. (evidence: src/index/reftable.rs; src/index/git.rs; tests/reftable_list.rs) (source: request)
- Valid plain file names in `tables.list` (including whitespace and blank lines) still resolve `HEAD`. Preserve listed order, the requirement that every listed table be readable and the existing retry for concurrent compaction. (evidence: src/index/reftable.rs; src/index/git.rs; tests/reftable_list.rs) (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)

## Source comparison
- Addressed: Wanted 1 and the Problem map to the first Decision and the six rejection scenarios. The feature description preserves the reproduction at `5e3a58c`; the path scenarios exercise the supplied parent-relative, nested and absolute examples using existing reftable bytes, with Git unavailable to the lookup.
- Addressed: Wanted 2 maps to the second Decision and the positive scenario for padded names and blank lines. Wanted 3 maps to the regression in `tests/reftable_list.rs` below, with the three supplied paths also exercised in Acceptance. Existing missing-table and unreadable-table coverage stays. (evidence: tests/reftable_list.rs)
- Superseded: passing an unchecked list entry to the filesystem. The Request's Decisions and Not wanted remain binding. No requested behavior is omitted or conflicts with the contract. The production guard and integration regression can be built without editing protected paths. (evidence: src/index/reftable.rs; tests/reftable_list.rs; .kogen/project.yaml)
- Historical context only: the Request records that attempt `758e8cc6` of `41d00333` ended with `shape/invalid_output: the shaper answered without calling any tool 3 consecutive times (no-tool limit); no submission was made`. This is not a product expectation.

## Tests
- Reject non-name entries without resolving any partial stack: extend `tests/reftable_list.rs` to call `git::read_head` and assert `None` separately for the requested parent-relative, nested and absolute paths even when each target is a real table that can resolve the fixture's HEAD; the acceptance scenarios additionally cover a backslash and both directory markers (regression)
- Preserve resolution for trimmed plain names with blank lines: keep `read_head_normalizes_reftable_list_and_requires_every_table` and exercise a padded plain filename in Acceptance, checking the exact Git commit id (existing)
- Preserve refusal of missing or unreadable listed tables: retain the existing checks in `read_head_normalizes_reftable_list_and_requires_every_table` (existing)

## Feasibility
- Acceptance calls `git::read_head(&Path) -> Option<String>` on a disposable Git directory. The compiled helper prints the exact id plus LF for `Some`, or `unresolved` plus LF for `None`. The fixture derives the id and table name from local Git before editing `tables.list`; the helper runs with an empty PATH. (evidence: src/index/git.rs; src/index/reftable.rs)
- Git 2.53.0 advertises reftable support; Rust 1.99.1 and Node are available (tool probe: exit 0). A scratch Git checkout produced a single packed reftable containing its resolvable HEAD, and the existing named normalization test passed (fixture probe: exit 0).
- The final observer accepted the resolved and unresolved outcomes and rejected a resolved result where unresolved was expected. The observer probes below prime the pinned Rust toolchain so installation diagnostics do not enter the expected output. The bounded proof diffs applied (correct against the baseline and each wrong patch checked against the correct overlay; generation probe: exit 0).
- evidence: {"id":"head-observer","kind":"observer","inputs":["src/index/git.rs","src/index/reftable.rs"],"observers":["features/steps/context-reftable-list-path-guard-v2__steps.js","features/steps/context-reftable-list-path-guard-v2__driver/head.rs"],"checks":[{"name":"good","command":"rustc --version >/dev/null 2>&1 && node features/steps/context-reftable-list-path-guard-v2__steps.js good","exit":0,"output":"Resolved and unresolved HEAD accepted as expected\n"},{"name":"bad","command":"rustc --version >/dev/null 2>&1 && node features/steps/context-reftable-list-path-guard-v2__steps.js bad","exit":1,"output":"Resolved HEAD rejected when unresolved was expected\n"}]}
