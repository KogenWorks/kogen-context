# Reject unknown reftable block types

Slug: context-reftable-reject-unknown-block
Model: not applicable — classifying the byte that stops a read-only lookup adds no state or transition
Acceptance:
- .kogen/intents/context-reftable-reject-unknown-block/acceptance.feature
- features/steps/context-reftable-reject-unknown-block__steps.js
- features/steps/context-reftable-reject-unknown-block__driver/lookup.rs
- features/steps/context-reftable-reject-unknown-block__driver/observe.rs

Distinguish an unreadable reftable from a missing ref when lookup reaches an unknown block type. A corrupt newer table must not expose stale refs from an older table. Preserve valid lookups and normal stack semantics for a genuine miss. Scope the change to this classification and its tests; do not extend validation into later blocks or scan after an already determined result.

## Decisions
- When `lookup` in `src/index/reftable.rs` leaves the ref-block loop at `pos < footer`, a byte other than `b'i'`, `b'o'`, or `b'g'` returns outer `None` (unreadable) instead of `Some(None)` (absent). This replaces the existing unconditional miss at the end of the loop. (evidence: src/index/reftable.rs) (source: request)
- When the first block-area byte of a newer table is unknown, `Stack::lookup` returns `None` rather than falling back to an older table. The stack already propagates an unreadable table returned by `lookup`; this is not a new stack traversal policy. (evidence: src/index/reftable.rs) (source: request)
- Valid reftables whose ref blocks are followed directly by the footer or by `i`, `o`, or `g` blocks continue to resolve references unchanged. A genuine miss still permits the older table to answer. (evidence: src/index/reftable.rs) (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- Every model call in every Kogen component goes through kogen-executor and its subscription sign-ins. No component other than kogen-executor calls a model provider's API or reads a provider API key. (source: request)
- Reusable modules inside a codebase come before extracting a library. (source: request)
- No AGENTS.md or GEMINI.md files. (source: request)
- Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. (source: request)

## Source comparison
- Addressed: Problem and Wanted 1 map to the first Decision and “Reject an unknown block after the ref section.” The feature preserves the reported command and diagnostic as historical evidence and uses the reported `X` byte on a fresh fixture. It does not depend on the reproducer being present as a named test.
- Superseded: the unconditional absent result for an unknown byte at the loop exit in `src/index/reftable.rs` is replaced by the unreadable result. Wanted 2 maps to the second Decision and “Do not read an older value after an unknown first block,” with a usable older value for the same key.
- Addressed: Wanted 3 maps to the third Decision and all four rows of “Keep reference lookup with a valid section boundary.” The tests distinguish a found ID, a true miss and the older value returned after that true miss.
- Addressed: the Request's four repository Decisions and Not wanted constraints are retained above. Nothing requested is omitted or conflicts with the protected baseline; the fix can be delivered in `src/index/reftable.rs` with scoped regression coverage.

## Tests
- An unknown byte encountered after ref blocks is unreadable rather than absent: add a focused native `lookup` regression for the reported corrupt block type; the first scenario observes the same distinction (unit)
- An unknown first block aborts the stack lookup: run the corrupt-first-block scenario through `Stack::open` and `Stack::lookup` on a temporary two-table stack whose older table contains the wanted ref (regression)
- The footer and all valid non-ref section boundaries preserve hits, misses and resolution from the older table on a true miss: run the valid section boundary outline and retain the existing real Git reftable coverage (scenario)

## Feasibility
- Observed Rust 1.99.1, Git 2.53.0, Node 24.21.0 and Cucumber 13.3.0; the focused existing `cargo test --locked --offline --test reftable_list` probe passed all 14 tests. Git's [reftable format](https://git-scm.com/docs/reftable) was retrieved as untrusted documentation and informed the fixture encoding, not the scope of the fix. In a separate scratch probe Git resolved the exact expected ref ID from fixtures with each of the four endings. All seven implementation-control patches passed `git apply` or `git apply --check` against their intended bases.
- The configured Cucumber runner uses the repository-pinned `rustc` with edition 2024 to compile a temporary copy of the actual reftable module with a thin adapter to its private interfaces. The executable takes `table TABLE_FILE REF_NAME` to call `lookup(&[u8], &[u8])` or `stack STACK_DIRECTORY REF_NAME` to open `tables.list` and call `Stack::lookup(&[u8])`. Both lookup methods return `Option<Option<Value>>`. The adapter reports `unreadable` for outer `None`, `absent` for `Some(None)`, and `id` plus a space and the lowercase hex ID for an ID value, each followed by exactly one newline. The fixtures and compiler outputs live under the environment's temporary directory; the steps neither call Git nor need history from the acceptance checkout.
- The final observer bytes accepted real hit, miss, older stack value and unreadable outputs and rejected swapped expectations. The known unreadable fixture has a mismatched repeated footer header, which already fails closed on the baseline and does not rely on the proposed block check.
- evidence: {"id":"lookup-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-reject-unknown-block__steps.js","features/steps/context-reftable-reject-unknown-block__driver/lookup.rs","features/steps/context-reftable-reject-unknown-block__driver/observe.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-reject-unknown-block__steps.js good","exit":0,"output":"Accepted actual hit, miss, older stack value and unreadable outcomes\n"},{"name":"bad","command":"node features/steps/context-reftable-reject-unknown-block__steps.js bad","exit":1,"output":"Rejected hit, miss, older stack value and unreadable mismatches\n"}]}
