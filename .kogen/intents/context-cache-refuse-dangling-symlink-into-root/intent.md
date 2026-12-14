# Refuse dangling cache links into the root

Slug: context-cache-refuse-dangling-symlink-into-root
Model: not applicable — this is a single cache path lookup against a filesystem fixture, not a lifecycle or state transition
Acceptance:
- .kogen/intents/context-cache-refuse-dangling-symlink-into-root/acceptance.feature
- features/steps/context-cache-refuse-dangling-symlink-into-root__steps.js
- features/steps/context-cache-refuse-dangling-symlink-into-root__driver/observe.rs

Fix `Cache::at(dir: &Path, root: &Path) -> Option<Cache>` in `src/index/cache.rs`. Treat a dangling symlink at the cache directory or an existing ancestor as a link to resolve, not as the first missing path component. Resolve absolute and relative targets, including chains; relative targets are relative to the containing directory of each link. Refuse destinations equal to or inside `root`. For a dangling link leading strictly outside `root`, return `Some(Cache)` with the resolved outside directory, including the missing suffix, not the input alias. A loop returns `None` without hanging. The cache lookup does not create missing directories. Preserve the existing canonical checkout-top boundary at the caller and the unrelated cache and search behavior. The fix and requested unit regressions fit in `src/index/cache.rs`; no protected path needs changing.

## Decisions
- Resolve dangling symlinks in the cache directory or an existing ancestor before deciding whether the cache destination is equal to, inside, or strictly outside root; retain the resolved directory on acceptance. (decision: D1, round 1) (evidence: src/index/cache.rs; src/index.rs) (source: request)
- A symbolic link loop in the cache directory path causes `Cache::at` to return `None` without hanging. (decision: D2, round 1) (evidence: src/index/cache.rs) (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- [all repositories] Reusable modules come before extracting a library. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files. (source: request)

## Source comparison
- Addressed: Wanted 1–2 and the reported `Cache::at` bug map to D1 and the relative-ancestor, absolute-leaf, chain and root-equality scenarios. The relative-ancestor scenario preserves `link -> app/missing` and the `link/kogen-context` argument. The equality scenario uses the existing root itself: a link that actually resolves to that directory is not dangling.
- Superseded: The old `src/index/cache.rs` resolution accepts the unresolved link spelling after canonicalization fails. D1 and the exact outside-path assertion replace that behavior, including the outside counterexample in Wanted 3. Ordinary missing suffixes and the existing search and cache location contracts remain supported.
- Addressed: Wanted 4 and 5 map to D2, the loop scenario and the `src/index/cache.rs` unit tests below. The observer calls `Cache::at` directly; search output alone cannot distinguish a refusal from accepting a path that later fails to publish. The production API and CLI output are unchanged.
- Addressed: The supplied slug, artifact paths, binding prefix and owner restrictions are retained in Acceptance, the feature and Decisions. No requested outcome is omitted and no new product surface is specified.

## Tests
- Relative dangling ancestor, absolute dangling leaf and a chained dangling link into root: add `repro_dangling_symlink_inside_root` in `src/index/cache.rs` (regression)
- Dangling link strictly outside root is accepted with the exact resolved path: add an outside-dangling `Cache::at` test in `src/index/cache.rs` (unit)
- Link loop returns `None`: add a `Cache::at` loop test in `src/index/cache.rs` (unit)
- Equality with root is refused and the existing ordinary missing suffix behavior is preserved: retain `a_cache_inside_the_root_is_refused` and `resolves_the_longest_existing_ancestor_and_appends_the_rest` in `src/index/cache.rs` (existing)

## Feasibility
- The configured Cucumber runner is in `.kogen/project.yaml`. The observer compiles the current cache module with a small appended entry point using the repo's Rust toolchain, then runs it with two absolute fixture paths. A normal observer exit has empty stderr and either `None` and a newline or `Some`, a newline and the full directory path followed by a newline. A timed-out process is a test failure, not a refusal; the deadline is only in the observer.
- The request reports `cargo test --locked --offline repro_dangling_symlink_inside_root`; that reproduction test is not tracked at HEAD. The local baseline probe found Rust 1.99.1, Node v24.21.0 and six passing existing cache unit tests. The correct scratch overlay passed the targeted cache unit tests, and its patch and the seven wrong overlay patches passed apply checks.
- evidence: {"id":"cache-path-observer","kind":"observer","inputs":["src/index/cache.rs","features/steps/context-cache-refuse-dangling-symlink-into-root__steps.js","features/steps/context-cache-refuse-dangling-symlink-into-root__driver/observe.rs"],"observers":["features/steps/context-cache-refuse-dangling-symlink-into-root__steps.js","features/steps/context-cache-refuse-dangling-symlink-into-root__driver/observe.rs"],"checks":[{"name":"good","command":"rustc --version >/dev/null 2>&1 && \"$KOGEN_NODE\" features/steps/context-cache-refuse-dangling-symlink-into-root__steps.js good","exit":0,"output":"accepted refusal and exact resolved path\n"},{"name":"bad","command":"rustc --version >/dev/null 2>&1 && \"$KOGEN_NODE\" features/steps/context-cache-refuse-dangling-symlink-into-root__steps.js bad","exit":23,"output":"rejected false acceptance, unresolved alias and false refusal\n"}]}
