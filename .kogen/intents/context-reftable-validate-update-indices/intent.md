# Validate reftable update indices

Slug: context-reftable-validate-update-indices
Model: not applicable — validation is local to one read-only lookup and introduces no state transitions
Acceptance:
- .kogen/intents/context-reftable-validate-update-indices/acceptance.feature
- features/steps/context-reftable-validate-update-indices__steps.js
- features/steps/context-reftable-validate-update-indices__driver/lookup.rs

Reject invalid update indices in `lookup` in `src/index/reftable.rs` instead of accepting them. Only change that validation and its tests; valid reference resolution stays the same.

## Decisions
- Interpret header bytes `8..16` as big-endian `u64` `min_update_index` and `16..24` as big-endian `u64` `max_update_index` for both supported header versions. If `min_update_index > max_update_index`, `lookup` returns outer `None`, meaning unreadable rather than `Some(None)`, meaning the key is absent. (evidence: src/index/reftable.rs) (source: request)
- For each ref record `lookup` decodes, including a nonmatching record, compute `min_update_index.checked_add(update_delta as u64)` (or use a `u64` delta directly). Return outer `None` if the addition overflows or if `min_update_index + update_delta > max_update_index`. This replaces decoding and discarding the delta. Do not scan beyond the existing lookup stopping points. (evidence: src/index/reftable.rs) (source: request)
- Bounds are inclusive. With `min_update_index <= max_update_index` and an in-range `update_delta`, valid reftables continue to resolve normally, including existing tables whose header range is `0..=0` and whose delta is zero. (evidence: src/index/reftable.rs) (source: request)
- Add focused unit coverage in `src/index/reftable.rs` for inverted bounds, an above-maximum sum, overflow, and successful in-range lookup. Preserve existing tests. (evidence: src/index/reftable.rs) (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)

## Source comparison
- Addressed and superseded: Problem and Wanted 1 replace the ignored header bounds with explicit big-endian `u64` validation in Decision 1 and “Reject inverted header bounds.” Problem and Wanted 2 replace the discarded delta with the checked sum in Decision 2 and the above-maximum, overflow and nonmatching-record scenarios. The feature records the reported main revision, command, names and diagnostics as historical evidence and uses new fixtures that reproduce the two failures without depending on the presence of the original reproducer tests.
- Addressed: Wanted 3 maps to Decision 3 and the zero-range, upper-bound and other in-range scenarios. Wanted 4 maps to Decision 4 and the focused unit coverage specified under Tests. The acceptance scenarios independently call the production lookup and distinguish unreadable from absent and a resolved ID.
- Addressed: Both repository Decisions and all Not wanted constraints are retained above. Nothing requested is omitted or conflicts with the protected baseline: production changes and native unit coverage belong in `src/index/reftable.rs`, not the toolchain or protected runner configuration.

## Tests
- An inverted header range is unreadable: add an inverted-range regression in the `src/index/reftable.rs` unit tests (regression)
- A decoded record with an update index above the maximum is unreadable even if its key does not match: add above-maximum lookup cases in the same module (regression)
- An overflowing update index is unreadable: add a `u64` overflow lookup case in the same module (unit)
- Inclusive in-range indices resolve to the original ID: add valid nonzero-range lookup cases at and within the boundaries in the same module (unit)
- Zero-range tables still resolve: retain `lookup_accepts_unpadded_end_of_ref_section` and `lookup_accepts_zero_aligned_padding` (existing)

## Feasibility
- Observed `rustc` 1.99.1 and Node 24.21.0; the focused existing reftable unit selection passed all eight tests. Git's [reftable format](https://git-scm.com/docs/reftable) was retrieved as untrusted documentation and informed the versioned header, record and biased varint encodings in the driver fixtures, not the scope of the fix. The correct and seven wrong control patches applied or passed `git apply --check` against their intended bases.
- Steps use configured Cucumber and the repository-pinned `rustc --edition=2024` to compile the actual reftable module, omitting only inner documentation comments for inclusion in the adapter. The executable takes the ref name as its sole argument and reads the fixture bytes from stdin to call `lookup(&[u8], &[u8]) -> Option<Option<Value>>`. It prints `unreadable` for outer `None`, `absent` for `Some(None)`, or `id` followed by a space and the lowercase hex ID for a direct ref, with one trailing newline. Compilation uses the environment's temporary directory; no Git history, new dependencies or external service is needed. The observer uses an already-detectable footer mismatch for the unreadable control, independent of the requested fix.
- evidence: {"id":"lookup-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-validate-update-indices__steps.js","features/steps/context-reftable-validate-update-indices__driver/lookup.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-validate-update-indices__steps.js good","exit":0,"output":"Accepted hit, miss and unreadable results\n"},{"name":"bad","command":"node features/steps/context-reftable-validate-update-indices__steps.js bad","exit":1,"output":"Rejected mismatched hit, miss and unreadable results\n"}]}
