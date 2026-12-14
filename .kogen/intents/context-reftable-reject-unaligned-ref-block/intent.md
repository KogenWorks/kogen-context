# Reject unaligned reftable ref blocks

Slug: context-reftable-reject-unaligned-ref-block
Model: not applicable — this changes the classification of a ref block boundary in a read-only lookup, with no lifecycle or persistent state.
Acceptance:
- .kogen/intents/context-reftable-reject-unaligned-ref-block/acceptance.feature
- features/steps/context-reftable-reject-unaligned-ref-block__steps.js
- features/steps/context-reftable-reject-unaligned-ref-block__driver/main.rs
- features/steps/context-reftable-reject-unaligned-ref-block__driver/observe.rs

When `lookup` crosses a ref block boundary in a table with nonzero declared alignment, reject a subsequent `b'r'` block at an unaligned offset. Preserve properly padded multi-block lookup and the option to omit trailing padding before the footer or a non-ref section. Limit the implementation and its native unit tests to `src/index/reftable.rs`.

## Decisions
- When `alignment != 0` and a ref block ends before the aligned boundary (`end % alignment != 0`), an immediately following `b'r'` at that unaligned offset makes `lookup` return outer `None` (unreadable), not `Some(None)` (absent) or a ref from that block. This replaces following an unaligned ref block when the padding is entirely missing. Do not extend the lookup into a full-table validation pass. (evidence: src/index/reftable.rs) (source: request)
- A last ref block may still end before the aligned boundary with no padding before the footer or `b'i'`, `b'o'`, or `b'g'`. Properly zero-padded ref blocks still resolve refs. Existing invalid-padding rejection and ordered lookup are unchanged. (evidence: src/index/reftable.rs) (source: request)
- Keep focused native unit coverage in `src/index/reftable.rs`: add the regression for the unaligned second block, add coverage for omitted final padding, and retain the existing successful zero-padding coverage. (evidence: src/index/reftable.rs) (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- Reusable modules inside a codebase come before extracting a library. (source: request)
- No AGENTS.md or GEMINI.md files. (source: request)
- No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. (source: request)

## Source comparison
- Addressed and superseded: the Problem and Wanted 1 replace the transition in `src/index/reftable.rs` that currently checks padding only when `table.get(end) == Some(&0)` and otherwise treats `end` as the next block start. The first Decision and “Reject the ref block before the aligned boundary” require unreadable instead. The feature description preserves the `f52497b` reproduction command, `aligned_table(&[], true)` and its reported failure; the executable fixture recreates that boundary and looks up the second ref, without relying on the historical test being checked in.
- Addressed: Wanted 2 maps to the second Decision, “Find the ref block after zero padding,” and the footer, `i`, `o`, and `g` rows of “Accept an unpadded end of the ref section.” The latter verify both a successful ref lookup and a genuine miss that must traverse the final boundary rather than return early.
- Addressed: Wanted 3 maps to the native regression, unit and existing coverage in Tests. The acceptance feature checks the same callable behavior independently of how those native tests are named or organized. The three Request decisions and Not wanted are retained in Decisions. No requested outcome is omitted, and the scoped edit does not touch the protected baseline.

## Tests
- An immediately following unaligned second ref block makes lookup unreadable: add a native unit regression in `src/index/reftable.rs` using the existing aligned-table fixture and querying the second block's ref (regression)
- Properly zero-padded ref blocks continue to resolve refs: retain `lookup_accepts_zero_aligned_padding` in `src/index/reftable.rs` (existing)
- Omitted trailing padding before the footer or a non-ref section still allows a hit and a genuine miss: add native unit coverage in `src/index/reftable.rs` using lookups that reach the end of the ref section on a miss (unit)

## Feasibility
- Observed `rustc` and Cargo 1.99.1 and Git 2.53.0, Node 24.21.0 and Cucumber 13.3.0. The focused `cargo test --locked --offline index::git::reftable::tests:: -- --nocapture` probe passed all four existing tests. The Git documentation search returned no sources; a direct [reftable format](https://git-scm.com/docs/reftable) fetch located the block alignment and ref block format text (retrieved, untrusted; consulted for fixture encoding only).
- The configured Cucumber runner uses `rustc --edition=2024` from the pinned toolchain to compile the actual reader with a thin adapter in an environment temporary directory. The observer binary takes `TABLE_FILE REF_NAME` and calls `lookup(&[u8], &[u8]) -> Option<Option<Value>>`. It prints `unreadable` for outer `None`, `absent` for `Some(None)`, and `id` followed by a space and the lowercase hexadecimal object ID for a direct ref, with one final newline. Each scenario creates its own fixture and removes it afterward. The runner needs neither Git history nor the historical reproducer test.
- The final observer bytes accepted known unreadable, hit and miss outcomes and rejected mismatches for each assertion. The known unreadable fixture has a mismatched repeated footer header so that this control does not depend on the missing feature. The implementation control patches passed `git apply --check` against their intended trees in scratch.
- evidence: {"id":"lookup-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-reject-unaligned-ref-block__steps.js","features/steps/context-reftable-reject-unaligned-ref-block__driver/main.rs","features/steps/context-reftable-reject-unaligned-ref-block__driver/observe.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-reject-unaligned-ref-block__steps.js good","exit":0,"output":"Accepted actual unreadable, hit and miss results\n"},{"name":"bad","command":"node features/steps/context-reftable-reject-unaligned-ref-block__steps.js bad","exit":1,"output":"Rejected mismatched lookup results\n"}]}
