# Reject empty reftable names and targets

Slug: context-reftable-reject-empty-name-and-symref
Model: not applicable — validation of decoded records adds no state or transition.
Acceptance:
- .kogen/intents/context-reftable-reject-empty-name-and-symref/acceptance.feature
- features/steps/context-reftable-reject-empty-name-and-symref__steps.js
- features/steps/context-reftable-reject-empty-name-and-symref__driver/main.rs
- features/steps/context-reftable-reject-empty-name-and-symref__driver/observe.rs

Reject empty decoded ref names and empty symbolic targets as unreadable reftables. Keep the distinction between an unreadable table, a missing ref, and a deletion. Scope the fix and its native unit tests to `src/index/reftable.rs`.

## Decisions
- `lookup` in `src/index/reftable.rs` returns `None` (unreadable table) when any ref record decodes to an empty ref name (`name.is_empty()`). (evidence: src/index/reftable.rs) (source: request)
- `lookup` in `src/index/reftable.rs` returns `None` (unreadable table) when a symbolic ref record (`suffix_type & 7 == 3`) has an empty target (`len == 0`). An encountered malformed record is unreadable even if its name differs from the wanted ref. (evidence: src/index/reftable.rs) (source: request)
- Existing valid ref records (deletions, object IDs, peeled object IDs, and non-empty symbolic refs) continue to resolve unchanged. In `Option<Option<Value>>`, a genuine miss remains `Some(None)`, and a valid deletion remains a found value; a peeled record still returns its primary ID. (evidence: src/index/reftable.rs) (source: request)
- Unit tests in `src/index/reftable.rs` verify that `lookup` returns `None` for both an empty ref name record and an empty symbolic ref target. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- Reusable modules inside a codebase come before extracting a library. (source: request)
- No AGENTS.md or GEMINI.md files. (source: request)
- No hard limits on time, size or tries anywhere in Kogen; only soft targets. (source: request)

## Source comparison
- Addressed: Wanted 1 and 2 are the first two Decisions and the rejection scenarios. The feature carries the supplied reproduction command, revision, diagnostic and old result shapes as historical evidence, and reproduces the two malformed records through `lookup` without depending on the historical test being present.
- Superseded: the two reported malformed records no longer produce a miss or a found symbolic value. Both now produce outer `None`, which the observer distinguishes from a genuine miss. The nonmatching symbolic case also distinguishes rejection during lookup from rejection only when the malformed ref is requested.
- Addressed: Wanted 3 maps to the third Decision and the four valid record scenarios; Wanted 4 maps to the native unit coverage in Tests, separate from the protected acceptance observer. The request's Decisions and Not wanted constraints are retained above. Nothing requested is omitted or conflicts with the protected baseline; the implementation and native tests do not require changing either the runner or the pinned toolchain.

## Tests
- An empty decoded ref name is unreadable rather than absent: add a focused `lookup` regression to the unit tests in `src/index/reftable.rs` (unit)
- An empty symbolic target is unreadable rather than a found or absent ref: add a focused `lookup` regression to the unit tests in `src/index/reftable.rs` (unit)
- Both malformed records reproduce through the actual lookup entry point: use the rejection scenarios to distinguish outer `None` from the prior outcomes (regression)
- The four valid ref record kinds keep their lookup results: use the valid-record scenarios and keep existing reftable tests (scenario)

## Feasibility
- Observed Git 2.53.0, Node on the configured Node 24.21.0 route, and the repository-pinned Rust 1.99.1. The initial bin filter `index::reftable::tests::` matched zero tests, and `--lib` was inapplicable because the package has no library target. The corrected `cargo test --locked --offline --bin kogen-context reftable::tests::` ran all six existing reftable unit tests successfully. Acceptance does not depend on test names. The bounded proof patches apply or pass `git apply --check` against their intended bases.
- The configured Cucumber runner uses `rustc` from the checkout with edition 2024. The adapter compiles the actual `src/index/reftable.rs` with only an observation function appended to its temporary copy. Its executable takes `TABLE_FILE REF_NAME` and calls `lookup(&[u8], &[u8])`. It emits one newline-terminated line: `unreadable` for `None`, `absent` for `Some(None)`, `deleted` for a found deletion, `id` and the lowercase hex ID for a found ID, or `symbolic` and the quoted UTF-8 target for a found symbolic ref in these ASCII fixtures. Temporary fixtures and executables use the environment's temp directory, not checkout history.
- Final observer controls reach all value renderings and distinguish absent from unreadable independently of the two new validations. The known-bad fixtures use a mismatched repeated footer header to induce unreadable on the baseline, and a valid miss as the counterexample for the unreadable expectation. The final good probe exited 0 and the final bad probe exited 1 with the exact outputs below.
- evidence: {"id":"lookup-observer","kind":"observer","inputs":["src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-reject-empty-name-and-symref__steps.js","features/steps/context-reftable-reject-empty-name-and-symref__driver/main.rs","features/steps/context-reftable-reject-empty-name-and-symref__driver/observe.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-reject-empty-name-and-symref__steps.js good","exit":0,"output":"Accepted known lookup results\n"},{"name":"bad","command":"node features/steps/context-reftable-reject-empty-name-and-symref__steps.js bad","exit":1,"output":"Rejected mismatched lookup results\n"}]}
