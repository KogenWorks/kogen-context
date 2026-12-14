# Reject invalid reftable padding

Slug: context-reftable-reject-invalid-padding
Model: not applicable — validation during a read-only lookup adds no persistent state or lifecycle transition
Acceptance:
- .kogen/intents/context-reftable-reject-invalid-padding/acceptance.feature
- features/steps/context-reftable-reject-invalid-padding__steps.js

Distinguish unreadable reftables from genuine misses when `lookup` crosses aligned padding. Replace the false miss when alignment crosses the footer or skips nonzero bytes. The change is confined to padding reached by lookup and its tests; previously resolved records and non-padding paths are unchanged.

## Decisions
- In `src/index/reftable.rs`, when `alignment != 0` and `table.get(end) == Some(&0)` lead `lookup` to compute an aligned `base`, return outer `None` (unreadable table), not `Some(None)` (absent ref), if `base > footer`. (evidence: src/index/reftable.rs) (source: request)
- Return outer `None` if any byte in `table[end..base]` is nonzero. (evidence: src/index/reftable.rs) (source: request)
- Aligned ref blocks with all-zero padding ending at or before `footer` continue to resolve present and absent refs normally. Preserve lookups that do not reach or take the padding branch. (evidence: src/index/reftable.rs) (source: request)
- Add unit coverage for both malformed padding cases and valid aligned zero padding in `src/index/reftable.rs`. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- Reusable modules inside a codebase come before extracting a library. (source: request)
- No AGENTS.md or GEMINI.md files. (source: request)

## Source comparison
- Addressed and superseded: the Problem and Wanted 1–2 map to the first two Decisions and the two rejection scenarios. An unreadable table replaces the false absence. The feature retains the exact reported reproduction and diagnostic as historical evidence, and exercises both corrupt layouts independently without requiring the historical test name.
- Addressed: Wanted 3 maps to the preservation Decision and the two valid scenarios. They cover padding ending at the footer, and a hit and a genuine miss after crossing padding before the footer.
- Addressed: Wanted 4 maps to the unit coverage Decision and the native test obligations below; the executable scenarios independently exercise the same outcomes through the production `lookup` interface.
- Addressed: the two repository Decisions and all Not wanted constraints are retained above. Nothing requested is omitted or conflicts with the protected baseline; the implementation and native tests can be changed in `src/index/reftable.rs` alone.

## Tests
- Alignment past the footer is unreadable: add a native `lookup` regression in `src/index/reftable.rs` that distinguishes outer `None` from `Some(None)` (unit)
- A nonzero byte inside padding is unreadable: add a native `lookup` regression in the same file with the first padding byte still zero and the aligned boundary in bounds (unit)
- Valid aligned zero padding preserves real hits and misses: cover a miss at the footer and a hit and miss beyond intervening zero padding in the same file (unit)

## Feasibility
- Use the configured Cucumber runner and pinned Rust 1.99.1 (`.kogen/project.yaml`, `rust-toolchain.toml`). The local step compiles a temporary copy of the production module with a thin observing adapter using `rustc --edition=2024`. The executable takes a table file and a ref name, calls `lookup(table: &[u8], wanted: &[u8]) -> Option<Option<Value>>`, and reports `unreadable`, `absent`, or `id` followed by a space and the lowercase hexadecimal ID, each with a newline. Temporary inputs and the executable require neither Git history nor network access.
- The observer controls exercise the actual hit and miss from aligned fixtures and an unreadable result from a mismatched footer header, which already fails closed on the baseline. The good control accepts these results; the bad control exercises the same assertions with mismatched observations and verifies that the assertions reject them. The correct and five wrong patches in `controls.json` passed `git apply --check` against their intended bases.
- evidence: {"id":"padding-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-reject-invalid-padding__steps.js"],"checks":[{"name":"good","command":"node features/steps/context-reftable-reject-invalid-padding__steps.js good","exit":0,"output":"Accepted actual hit, miss and unreadable results\n"},{"name":"bad","command":"node features/steps/context-reftable-reject-invalid-padding__steps.js bad","exit":1,"output":"Rejected mismatched hit, miss and unreadable results\n"}]}
