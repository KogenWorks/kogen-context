# Ignore blank lines in reftable lists

Slug: context-reftable-ignore-blank-lines
Model: not applicable — line normalization changes no persistent state or lifecycle.
Acceptance:
- .kogen/intents/context-reftable-ignore-blank-lines/acceptance.feature
- features/steps/context-reftable-ignore-blank-lines__steps.js
- features/steps/context-reftable-ignore-blank-lines__driver/head.rs

Currently `Stack::open` treats an empty line of `reftable/tables.list` as a table name, so trying to read the directory makes `reftable::head` return `None`. Replace raw line interpretation in `src/index/reftable.rs` with trimmed names, skipping lines that become empty. Keep the listed order and the full-stack requirement: an unreadable or missing named table still leaves HEAD unresolved. Leave the existing snapshot retry for concurrent compaction unchanged; do not add comments, fallbacks, options or unrelated changes. (evidence: src/index/reftable.rs; src/index/git.rs)

## Decisions
- `Stack::open` trims each line of `reftable/tables.list` and skips empty lines so `reftable::head` resolves `HEAD` to the commit id when `tables.list` contains trailing or interspersed blank lines or CRLF endings. (decision: D1, round 1) (evidence: src/index/reftable.rs; src/index/git.rs) (source: request)
- A missing or unreadable table name listed in `tables.list` still causes `Stack::open` to fail and return `None`. (decision: D2, round 1) (evidence: src/index/reftable.rs; src/index/git.rs) (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- [all components] Every model call in every Kogen component goes through kogen-executor and its subscription sign-ins. No component other than kogen-executor calls a model provider's API or reads a provider API key. Reason: kogen-doctor was built calling OpenAI's API with a key and cannot run on any host. Decided by Almir in chat on 9 Dec 2026, restated 11 Dec 2026. (source: request)
- [all repositories] Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)

## Source comparison
- Addressed: the Request's problem and Wanted 1 map to D1 and the first three acceptance scenarios. The feature description preserves the reported command and before/after record; the first scenario repeats the same append operation with an independently observed Git commit id on a local fixture. The other scenarios exercise blank and whitespace-only lines between real names, and CRLF with padding on names. The historical test command is evidence, not an acceptance prerequisite.
- Addressed: Wanted 2 maps to D2 and the last two scenarios. Each starts with a resolvable stack and adds a nonblank entry that is missing or cannot be read as a file, so accepting a partial stack fails the assertion.
- Superseded: treating blank lines as file names, not failing on missing or unreadable nonblank names. The Request's Decisions and Not wanted remain binding as listed above. No requested behavior is omitted or conflicts with the contract. No protected implementation edit is required. (evidence: src/index/reftable.rs; .kogen/project.yaml)

## Tests
- Normalize table-list lines without changing resolved HEAD: add a focused `read_head` regression against a local reftable checkout for appended and interspersed blanks, whitespace-only lines, and padded names with CRLF (regression)
- Refuse a partial stack: cover missing and unreadable listed tables at the same `read_head` boundary, asserting `None` (integration)
- Preserve current reftable lookup without Git: keep `head_commit_reads_current_reftable_without_git` and the existing CLI coverage (evidence: src/index/git.rs; tests/reftable.rs) (existing)

## Feasibility
- Acceptance calls `read_head(&Path) -> Option<String>` on the fixture Git directory, which invokes the actual reftable resolver. The compiled helper prints the exact id plus LF for `Some`, or `unresolved` plus LF for `None`. Git supplies the expected id before the edit; the helper runs with an empty PATH. (evidence: src/index/git.rs; src/index/reftable.rs)
- Local probes found Git 2.53.0, Rust 1.99.1 and Node; Git created a reftable checkout. Default compaction left one table, and the trial `reftable.autoCompact` setting did not produce two. A fixture-local `reftable.geometricFactor=1` on the second ref update produced multiple tables, as required for actual interspersed lines. The isolated fixture does not change application settings.
- The initial observer smoke probe accepted both real outcomes and rejected both inverted expectations. Final-byte good and bad commands repeated that result independently. Scratch generation produced the bounded implementation controls, and a separate probe verified that the correct patch applies to the checkout and all five wrong patches apply after it.
- evidence: {"id":"head-observer","kind":"observer","inputs":["src/index/git.rs","src/index/reftable.rs"],"observers":["features/steps/context-reftable-ignore-blank-lines__steps.js","features/steps/context-reftable-ignore-blank-lines__driver/head.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-ignore-blank-lines__steps.js good","exit":0,"output":"Both real HEAD outcomes accepted\n"},{"name":"bad","command":"node features/steps/context-reftable-ignore-blank-lines__steps.js bad","exit":1,"output":"Both wrong HEAD expectations rejected\n"}]}
