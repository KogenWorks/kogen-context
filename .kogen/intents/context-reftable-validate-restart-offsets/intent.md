# Validate reftable restart offsets

Slug: context-reftable-validate-restart-offsets
Model: not applicable — validation is local to a read-only lookup and introduces no state transitions
Acceptance:
- .kogen/intents/context-reftable-validate-restart-offsets/acceptance.feature
- features/steps/context-reftable-validate-restart-offsets__steps.js
- features/steps/context-reftable-validate-restart-offsets__driver/lookup.rs

In `src/index/reftable.rs`, `lookup(table: &[u8], wanted: &[u8]) -> Option<Option<Value>>` currently uses the restart count to locate the end of the record region but ignores the offset values. Replace that unchecked read with restart offset validation. Outer `None` means unreadable, not `Some(None)` (an absent key). Leave other Git and reftable behavior unchanged. (evidence: src/index/reftable.rs; src/index/git.rs)

## Decisions
- For every ref block in `lookup`, every 3-byte big-endian restart offset in `table[records_end..end - 2]` must lie within `pos - base + 4 .. records_end - base` (inclusive start, exclusive end) and must be strictly greater than the previous restart offset in that block. Any violation returns outer `None`, even if the wanted key is in the first record of that block. (decision: D1, round 1) (evidence: src/index/reftable.rs) (source: request)
- The bounds are relative to the file start in the first block (`base = 0`, `pos = header`) and relative to the aligned block start thereafter (`pos = base`). Ref blocks with `restarts == 0` or valid strictly increasing in-bounds restart offsets keep their existing behavior in both layouts. (decision: D2, round 1) (evidence: src/index/reftable.rs) (source: request)
- Preserve the existing lookup stopping points: the whole restart list of each encountered ref block is checked before that block can yield a result, but lookup does not read later blocks it would not otherwise reach. Validation is limited to the requested numeric bounds and order, not whether an offset points to a particular record. (decision: D3, round 1) (evidence: src/index/reftable.rs) (source: request)
- Add focused unit tests in `src/index/reftable.rs` for unreadable offsets below the range and at or past the upper bound, duplicates and decreases, and successful lookup with valid multiple restarts. Keep useful existing coverage. (evidence: src/index/reftable.rs) (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution: Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. A commit that shows Unverified or a test identity is removed from main at once. Refines dec-never-disable-commit-signing-20261008. (source: request)
- [kogen] No hard limits on time, size or tries: No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)

## Source comparison
- Addressed and superseded: Problem and Wanted 1 replace the ignored three-byte offsets with D1–D3. The two reported patches to `aligned_table(&[], false)` on `f39f2c0e` are executable in “Reject the reported corrupt offset”; the historical command and observed result are recorded in the feature description. The boundary, high-byte, duplicate and decreasing scenarios distinguish rejection from a resolved or absent ref.
- Addressed: Wanted 2 maps to D2 and the first and aligned block scenarios for increasing offsets and zero counts. D3 and the unread later block scenario keep the existing search boundary, not a whole-table scan. Git's writer rules for nonempty lists and record starts do not replace the request's explicit reader compatibility and numeric-only scope.
- Addressed: Wanted 3 maps to the native unit coverage in Tests. Acceptance calls `lookup` directly through the owned adapter, so it checks the actual nested result and does not rely on new unit test names or Git history.
- Addressed: All four owner decisions and Not wanted are retained under Decisions. No requested outcome is omitted or conflicts with protection: only `src/index/reftable.rs` needs production and native test edits; the toolchain and runner configuration stay unchanged.

## Tests
- Below-range and at-or-above-range offsets return outer `None`: add lookup regressions in the `src/index/reftable.rs` test module using the reported first-block fixture and boundary cases (regression)
- Duplicates and decreases return outer `None` even when the wanted ref is present in that block: add lookup cases with otherwise in-range offsets in the same module (regression)
- Strictly increasing in-bounds offsets preserve lookup: add successful multi-restart cases for the first block and a subsequent aligned block in the same module (unit)
- Zero restarts do not alter lookup: cover successful zero-count lookup in both layouts in the same module (unit)
- Lookup keeps its early exits: retain `lookup_stops_before_later_invalid_record`; the feature also exercises an unread later block with a corrupt restart list (existing)

## Feasibility
- `cargo test --locked --offline --bin kogen-context reftable::tests::` ran all ten existing tests successfully on Rust 1.99.1; the configured Node reported 24.21.0. The defining module and its HEAD caller are local. (evidence: rust-toolchain.toml; src/index/reftable.rs; src/index/git.rs; .kogen/project.yaml)
- [Git reftable format](https://git-scm.com/docs/reftable) (retrieved, untrusted) confirms the three-byte entries, block-relative offsets and inclusion of the file header in first-block offsets. Used to confirm fixture encoding, not to expand validation beyond the request.
- The configured Cucumber runner invokes the owned steps. The steps use the pinned `rustc --edition=2024` to compile the real reftable module, omitting only inner documentation comments for inclusion, in the environment's temporary directory. The adapter takes the requested key as its sole argument and reads the fixture from stdin. It prints `unreadable` for outer `None`, `absent` for `Some(None)`, or `id` followed by a space and the lowercase hex ID for a direct ref, with one trailing newline. No Git revision, live checkout, new dependency or network service is needed by acceptance. (evidence: rust-toolchain.toml; .kogen/project.yaml; src/index/reftable.rs)
- The bounded correct patch applied in scratch, and the seven wrong patches passed `git apply --check` against it. The observer controls exercise a valid aligned block (hit and miss) and a footer mismatch (unreadable) independently of the missing restart validation.
- evidence: {"id":"lookup-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-validate-restart-offsets__steps.js","features/steps/context-reftable-validate-restart-offsets__driver/lookup.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-validate-restart-offsets__steps.js good","exit":0,"output":"Accepted hit, miss and unreadable results\n"},{"name":"bad","command":"node features/steps/context-reftable-validate-restart-offsets__steps.js bad","exit":1,"output":"Rejected mismatched hit, miss and unreadable results\n"}]}
