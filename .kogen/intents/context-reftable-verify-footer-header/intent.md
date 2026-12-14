# Verify reftable footer headers

Slug: context-reftable-verify-footer-header
Model: not applicable — byte validation adds no state or transitions
Acceptance:
- .kogen/intents/context-reftable-verify-footer-header/acceptance.feature
- features/steps/context-reftable-verify-footer-header__steps.js
- features/steps/context-reftable-verify-footer-header__driver/head.rs

Reject a reftable encountered during lookup if its repeated footer header differs from its leading header. Continue resolving HEAD from valid Git-produced v1 and v2 reftables as before. No comments, no fallbacks, no options, nothing beyond the outcomes above. This does not add CRC validation, recovery, or broader corruption checks.

## Decisions
- `lookup` in `src/index/reftable.rs` requires `table[footer..footer+header]` to match `table[..header]` byte for byte, using the 24-byte v1 header or the 28-byte v2 header. A mismatch returns outer `None`, not an absent key. (source: request)
- When the repeated footer header bytes do not match the leading header bytes, `lookup` returns `None` and `git::read_head` returns `None` instead of returning a commit ID from the corrupted table. Do not recover an older commit from another table on that mismatch. The current reader already propagates an unreadable table. (evidence: src/index/reftable.rs; src/index/git.rs) (source: request)
- Valid v1 and v2 reftables produced by Git continue to resolve HEAD as before. (source: request)
- Reusable modules inside a codebase come before extracting a library. (source: request)
- No AGENTS.md or GEMINI.md files. (source: request)
- Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. (source: request)

## Source comparison
- Addressed: Wanted 1 and 2 are the first two Decisions and the rejection steps in both version scenarios. The Problem's `cargo test --locked --offline --test repro_reftable_footer_tmp` is historical evidence, not an acceptance dependency. The feature records the reported ID and replays the same v1 footer-magic flip on a fresh Git fixture, with the expected valid ID obtained independently from Git. It also checks the remaining repeated-header bytes and the v2 width.
- Superseded: the current `lookup` can return a record after calculating the footer offset without comparing the repeated header; the new contract requires rejection of that table, not a miss that allows the older table to answer. (evidence: src/index/reftable.rs)
- Addressed: Wanted 3 is the intact HEAD check in both scenarios and the kept native valid-reftable coverage. The Request's Decisions and Not wanted constraints are carried above. Nothing requested is omitted or conflicts with the protected-path baseline; production changes are scoped to validation in `src/index/reftable.rs` and focused regression coverage.

## Tests
- A repeated header mismatch makes lookup unreadable, not absent: add a focused `lookup` regression for matching and mismatched full headers at both widths (unit)
- A corrupted repeated header leaves HEAD unresolved: both footer-header scenarios call `git::read_head(&Path)` on a real Git stack, with the newest table corrupted one byte at a time and an older valid HEAD still in the stack (regression)
- Valid Git v1 and v2 tables resolve HEAD: both intact scenario checks and the existing `head_commit_reads_current_reftable_without_git` test (existing)

## Feasibility
- Git's [reftable format, Footer](https://git-scm.com/docs/reftable#_footer) was retrieved as untrusted documentation and confirms 68- and 72-byte footers located from the end of the file. The request, not the format guide, defines the scope of this validation.
- Git 2.53.0 produced v1 with SHA-1 and v2 with SHA-256, with two tables retained when the older update also created tags (fixture probes: exit 0). Rust 1.99.1 and the configured Cucumber 13.3.0 were available. The existing named valid-reftable test passed with `cargo test --locked --offline head_commit_reads_current_reftable_without_git` (probe: exit 0).
- The acceptance observer compiles against the checked-out Rust reader using the pinned `rustc`. It takes the fresh fixture's `.git` directory, runs with an empty PATH, and prints the exact Git HEAD ID plus newline for `Some(id)` or `unresolved` plus newline for `None`. The known outcomes below are from an intact observed table and a listed table removed from the fixture; neither needs the missing footer check. Both exact observer outputs and exit statuses were observed with the retained helper bytes.
- evidence: {"id":"head-observer","kind":"observer","inputs":["src/index/git.rs","src/index/reftable.rs","rust-toolchain.toml"],"observers":["features/steps/context-reftable-verify-footer-header__steps.js","features/steps/context-reftable-verify-footer-header__driver/head.rs"],"checks":[{"name":"good","command":"node features/steps/context-reftable-verify-footer-header__steps.js good","exit":0,"output":"Accepted resolved and unresolved HEAD outputs\n"},{"name":"bad","command":"node features/steps/context-reftable-verify-footer-header__steps.js bad","exit":1,"output":"Rejected unresolved intact HEAD and resolved corrupted HEAD\n"}]}
