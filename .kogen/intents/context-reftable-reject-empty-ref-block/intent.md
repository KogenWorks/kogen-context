# Reject empty reftable ref blocks

Slug: context-reftable-reject-empty-ref-block
Model: not applicable — validation within one read-only lookup adds no state transition
Acceptance:
- .kogen/intents/context-reftable-reject-empty-ref-block/acceptance.feature
- features/steps/context-reftable-reject-empty-ref-block__steps.js
- features/steps/context-reftable-reject-empty-ref-block__driver/lookup.rs

Distinguish a corrupt empty ref block from a genuine miss. Limit the production change and native regression coverage to `src/index/reftable.rs`.

## Decisions
- `lookup` in `src/index/reftable.rs` returns `None` whenever a ref block (`'r'`) has zero record bytes (`records.is_empty()`). This replaces `Some(None)` for the corrupt block with outer `None`, meaning unreadable. The rule applies to first and subsequent ref blocks, including when a preceding block already supplies a match or determines an ordered miss. (evidence: src/index/reftable.rs) (source: request)
- Valid tables with zero `'r'` blocks (header + footer only) and valid `'r'` blocks with one or more records keep their existing behaviour. A table with just a header and footer still returns `Some(None)`. Having zero restart offsets does not by itself make a ref block empty. (evidence: src/index/reftable.rs) (source: request)
- Add unit tests in `src/index/reftable.rs` for an empty first ref block, an empty ref block after a valid block, and a table with no ref blocks. (evidence: src/index/reftable.rs) (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution: Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. A commit that shows Unverified or a test identity is removed from main at once. Refines dec-never-disable-commit-signing-20261008. (source: request)
- [kogen] No hard limits on time, size or tries: No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)

## Source comparison
- Addressed and superseded: Problem and Wanted 1 map to the first Decision and four rejection scenarios. Outer `None` replaces the false absence and takes precedence over any result from a preceding block. The feature description preserves the reported revision, reproduction command, diagnostic and first-block bytes; the scenarios exercise those bytes and the later-block layout through production `lookup` without requiring the historical reproducer test.
- Addressed: Wanted 2 maps to the preservation Decision and the three valid-table scenarios. These distinguish a valid table with no ref blocks from an empty ref block, and keep successful resolution and genuine misses with records present.
- Addressed: Wanted 3 maps to the unit-test Decision and Tests below. The independent acceptance adapter does not replace the required unit coverage in `src/index/reftable.rs`.
- Addressed: All four repository Decisions and Not wanted constraints are retained. Nothing requested is omitted or conflicts with protection: no production change to the pinned toolchain, runner configuration, model configuration or acceptance artifacts is needed in Build.

## Tests
- An empty first ref block is unreadable: add a native lookup regression covering the reported first-block encoding (regression)
- A later empty ref block overrides any preceding lookup result: add native lookup cases for a valid preceding block with a hit, an ordered miss, and a key beyond its records (regression)
- A table with no ref blocks yields a genuine miss: explicitly cover the header-and-footer-only table in native lookup tests, retaining the positive assertion in `lookup_rejects_mismatched_footer_headers` (unit)
- Nonempty valid ref blocks retain their results: retain `lookup_accepts_multiple_and_zero_restarts` and `lookup_accepts_unpadded_end_of_ref_section`, and exercise a later record in the same block in acceptance (existing)

## Feasibility
- Observed Rust 1.99.1 and Node 24.21.0. The baseline `cargo test --locked --offline index::git::reftable::tests::` passed all 12 selected unit tests, including the test for an unrelated malformed later record. The correct control overlay also passed the 12 tests, and all seven wrong patches passed `git apply --check` against it.
- Configured Cucumber steps use Node with `node:zlib` CRC32 and the pinned `rustc --edition=2024`. The driver compiles the production module in the environment's temporary directory, removing only the inner documentation lines for `include!`. It accepts a ref name as its sole argument and reads the fixture bytes from stdin to call `lookup(table: &[u8], wanted: &[u8]) -> Option<Option<Value>>`. It prints `unreadable` for outer `None`, `absent` for `Some(None)`, or `id` followed by a space and the lowercase hexadecimal direct-ref ID, each with a newline. No Git history, network service or new dependency is required once the configured tools are installed.
- The observer controls exercise valid hits and misses and use an invalid header magic for an already-rejected input, independent of the requested fix. The same comparison used in the steps accepts the actual outputs in the good control and rejects intentionally mismatched expectations in the bad control.
- evidence: {"id":"lookup-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-reject-empty-ref-block__steps.js","features/steps/context-reftable-reject-empty-ref-block__driver/lookup.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-reject-empty-ref-block__steps.js good","exit":0,"output":"Accepted actual hit, miss and unreadable results\n"},{"name":"bad","command":"node features/steps/context-reftable-reject-empty-ref-block__steps.js bad","exit":1,"output":"Rejected mismatched hit, miss and unreadable results\n"}]}
