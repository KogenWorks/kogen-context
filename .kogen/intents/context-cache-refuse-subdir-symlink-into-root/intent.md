# Refuse unsafe index cache directories

Slug: context-cache-refuse-subdir-symlink-into-root
Model: not applicable — cache selection is a single validation against the current filesystem, not a lifecycle change
Acceptance:
- .kogen/intents/context-cache-refuse-subdir-symlink-into-root/acceptance.feature
- features/steps/context-cache-refuse-subdir-symlink-into-root__steps.js
- features/steps/context-cache-refuse-subdir-symlink-into-root__driver/observe.rs

Fix `Cache::at(dir: &Path, root: &Path) -> Option<Cache>` in `src/index/cache.rs`. An outside cache base is no longer sufficient. Refuse the cache if any of `index-v1`, `index-v1/commits`, or `index-v1/trees` resolves to the canonical `root` or somewhere inside it, including via live or dangling links, or if any of these paths contains a symlink loop. Return `None` without creating files or directories under `root`. Continue returning `Some(Cache)` for a safe outside cache with missing index directories or index paths that resolve outside `root`. Preserve the existing cache-base check and the search behavior when no cache is available. The fix and unit tests need no protected implementation edits. (evidence: src/index/cache.rs; src/index.rs; .kogen/project.yaml)

## Decisions
- Keep the canonical checkout top as the root boundary in search, rather than the possibly narrower search root. (decision: D1, round 1) (evidence: src/index/cache.rs; src/index.rs; contract/README.md) (source: request)
- When `<cache>/index-v1`, `<cache>/index-v1/commits`, or `<cache>/index-v1/trees` points inside `root`, `Cache::at` returns `None` and creates no files or directories inside `root`. (source: request)
- Refuse a link to `root` itself as well as a link inside it. Each of the three index paths is checked independently; a safe destination on one path does not make an unsafe destination on another acceptable. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- [all repositories] Reusable modules come before extracting a library. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files. (source: request)

## Source comparison
- Addressed: Wanted 1–2 are the path checks and no-creation guarantee above. Acceptance checks the reported `index-v1` layout, both child placements, live and dangling destinations, a dangling chain, equality with `root`, and loops. It calls `Cache::at` itself and checks the full root listing around the call, so a failed publication cannot masquerade as refusal.
- Superseded: The request reports `cargo test repro_index_v1_symlink_to_existing_root_dir -- --nocapture` returning an accepted cache that let `publish(&c.commit_file("deadbeef"), b"data")` create `<root>/sub/commits/deadbeef` (`escaped_exists=true`). The first scenario preserves the reported link layout and verifies the replacement outcome: no cache is returned and no root entry appears. It does not attempt a publication through the unsafe link.
- Addressed: Wanted 3 maps to the missing-directory and external-destination scenarios. The existing base-path and checkout-top contracts stay in force (D1); there is no CLI, cache format, or policy change elsewhere.
- Addressed: Wanted 4 maps to the cache unit regressions under Tests. Both owner decisions and all scope exclusions are in Decisions; the slug, feature, and independently owned bindings are in Acceptance. No requested outcome is omitted.

## Tests
- Unsafe live and dangling index paths are refused at each of the three placements without creating entries in root: add focused `Cache::at` coverage in `src/index/cache.rs`, including `repro_index_v1_symlink_to_existing_root_dir` for the reported live index-v1 layout (regression)
- Equality with root and symlink loops are refused: add `Cache::at` boundary and loop coverage in `src/index/cache.rs` (unit)
- Missing index paths and links that resolve outside root remain usable: add `Cache::at` acceptance-result coverage in `src/index/cache.rs` (unit)
- The cache selection boundary and no-creation guarantee hold on the real filesystem: run the scenarios in `acceptance.feature` through `Cache::at` (integration)
- Existing base-directory rules and direct scans when no usable cache exists are preserved: retain `a_cache_inside_the_root_is_refused` and `no_index_and_nothing_written_without_a_git_checkout_or_a_cache_outside_the_checkout` (evidence: src/index/cache.rs; tests/index.rs) (existing)

## Feasibility
- The configured Cucumber runner uses the repository's Node environment; the observer compiles the current cache module with the appended entry point using Rust 1.99.1, then passes absolute cache and root fixture paths. Success means exit 0, empty stderr, and exactly `Some\n` or `None\n` on stdout. A subprocess failure or timeout is not a cache refusal. (evidence: .kogen/project.yaml; rust-toolchain.toml)
- The toolchain probe completed successfully. `cargo test --locked --offline index::cache::tests` passed all nine existing cache unit tests on the unchanged tree. Scratch generation verified that the correct and seven wrong overlay patches apply against their respective source bytes.
- evidence: {"id":"cache-subdirectory-observer","kind":"observer","inputs":["src/index/cache.rs","features/steps/context-cache-refuse-subdir-symlink-into-root__steps.js","features/steps/context-cache-refuse-subdir-symlink-into-root__driver/observe.rs"],"observers":["features/steps/context-cache-refuse-subdir-symlink-into-root__steps.js","features/steps/context-cache-refuse-subdir-symlink-into-root__driver/observe.rs"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-cache-refuse-subdir-symlink-into-root__steps.js good","exit":0,"output":"accepted correct decisions and unchanged root\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-cache-refuse-subdir-symlink-into-root__steps.js bad","exit":23,"output":"rejected false acceptance, false refusal and a new root entry\n"}]}
