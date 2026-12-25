# Add living spec checked by every build

Slug: living-spec-checked-by-every-build
Model: not applicable — adds a living specification and check wiring without changing production state or transitions
Acceptance:
- .kogen/intents/living-spec-checked-by-every-build/acceptance.feature
- features/steps/living-spec-checked-by-every-build__steps.js

Add a zero-dependency living behavioral specification under `spec/` and register it as the `spec` check in `.kogen/project.yaml` so every Build runs it. During Build, fetch branch `lab/living-spec` of this repository and apply its single commit's files under `spec/` to the working tree uncommitted (the `.kogen/project.yaml` line comes only from the protected replacement below); everything below must hold whether or not `lab/living-spec` is reachable.

Add no new crates, make no changes outside `spec/` and `.kogen/project.yaml`, and include no comments, docstrings, or TODOs in code:

- `spec/README.md`: maps the product, the living spec layout under `spec/`, and `sh spec/check.sh`, and states plainly why `spec/check.sh` does not run a separate Quint model: the maintained model under `.kogen/models/quint-spec-replay-overhaul/model.qnt` is already replayed against the real binary by `tests/lifecycle.rs` during `cargo test`, and the executable Gherkin scenarios cover the remaining cache-inside-checkout guard without adding Quint startup latency or requiring `quint` during direct check reruns.
- Three prose topic files under `spec/prose/`: `spec/prose/cli-and-request.md`, `spec/prose/search-and-read.md`, and `spec/prose/index-and-cache.md`.
- 25 executable Gherkin scenarios across `spec/features/`:
  - `spec/features/cli-and-request.feature` (7 scenarios covering `version` against the Cargo package version without hardcoding a release number, `--help`, usage refusals, malformed JSON, `unsupported_version` precedence, non-echoing schema refusals naming the offending field, and the 1 MiB input cap).
  - `spec/features/search-and-read.feature` (10 scenarios covering exact case-sensitive search, skipping binary and `.git` paths, limits and truncation, ranked 7-tier ordering, bounded inclusive reads, range/path-escape/non-text/missing-root refusals, and unversioned CLI parity).
  - `spec/features/index-and-cache.feature` (8 scenarios covering cold build, warm reuse without invoking `git` or rewriting the cache plus verifying warm search without `git` skips reading `src/other.go` when the cached snapshot trusts its stat, working-tree overlay on edited, added, and deleted files including an unmatched tracked file, revision moves, truncated commit index and tree snapshot self-repair verified by restored valid header and byte length, refusing caches inside the checkout via symlink, unwritable cache and missing-`git` fallback, and 7-day regular-file pruning that preserves a symlink whose link and target are both older than 7 days).
- Native Rust runner `spec/runner.rs` and executable `spec/check.sh` (mode 0755), keeping nothing under `tests/` so `cargo test` does not duplicate it. `spec/check.sh` compiles `spec/runner.rs` with `rustc --edition 2024` into the Cargo target directory when missing or changed and runs it. `spec/runner.rs` builds the binary with `cargo build --locked --offline --bin kogen-context`, parses every `.feature` file in `spec/features/`, and runs all 25 scenarios offline in isolated temporary directories (pre-aging the two Git fixtures that need non-racy snapshots while building the binary and running the other 23 scenarios concurrently so wall time stays near the 2-second racy-window floor), failing on any parse error (including unexpected lines before `Feature:` or before a scenario's first step), missing `Then`, unbound step, or broken assertion.

Wire the living spec into `.kogen/project.yaml` using `.kogen/intents/living-spec-checked-by-every-build/protected-changes.json` (an array of `path`, `before`, and `after` entries in standard padded base64), keeping every existing line of `.kogen/project.yaml` byte for byte and inserting only `- {name: spec, run: 'sh spec/check.sh'}` directly after the build check.

Do not change production source under `src/`, `Cargo.toml`, `Cargo.lock`, `Makefile`, existing tests under `tests/`, existing contract or corpus fixtures, or existing files under `features/steps/`. CLI output, version 1 request validation, search and ranking order, bounded reads, Git index and cache behavior, earlier Intents, and existing unit and integration tests remain unchanged.

## Decisions
- Wire the spec check into .kogen/project.yaml via protected-changes.json directly after the build check, keeping every existing line byte for byte. (decision: D1, round 1) (constraint: Insert only - {name: spec, run: 'sh spec/check.sh'} after the build check) (constraint: Leave src, Cargo.toml, Cargo.lock, Makefile, tests, contract, corpus fixtures, and existing features/steps files unchanged) (evidence: .kogen/project.yaml; Cargo.toml; Makefile) (source: request)
- Add the zero-dependency living specification under spec/ with a standalone Rust runner compiled by spec/check.sh, keeping nothing under tests/ so cargo test does not duplicate it. (decision: D2, round 1) (constraint: No new crates, no code comments, docstrings, or TODOs) (constraint: spec/check.sh must be executable (mode 0755) and run offline) (evidence: Cargo.toml; contract/README.md) (source: request)
- Run no separate Quint model from spec/check.sh because tests/lifecycle.rs already replays .kogen/models/quint-spec-replay-overhaul/model.qnt against the real binary during cargo test. (decision: D3, round 1) (constraint: Document this rationale in spec/README.md) (evidence: tests/lifecycle.rs; contract/README.md) (source: request)
- Verifying that spec/runner.rs keeps wall time near the 2-second racy-window floor needs human evaluation because host load varies and the request states no fixed numeric wall-time ceiling. (decision: D4, round 1) (constraint: spec/runner.rs pre-ages the two non-racy Git fixtures while building the binary and running the other 23 scenarios concurrently) (evidence: tests/lifecycle.rs) (source: request)

## Source comparison
- Addressed: living specification layout under `spec/` (`spec/README.md`, `spec/prose/` topic files, 25 scenarios across `spec/features/`, `spec/runner.rs`, executable `spec/check.sh`) and optional `lab/living-spec` fetch during Build; verified by Scenario 1, Scenario 2, and Scenario 3.
- Addressed: strict runner failure on parse errors (unexpected lines before `Feature:` or before a scenario's first step), missing `Then`, and unbound steps; verified by Scenario 3.
- Addressed: wall-time proximity to the 2-second racy-window floor is recorded as needing human evaluation in D4 because host load varies and no numeric ceiling is specified.
- Addressed: `.kogen/project.yaml` replacement inserting `- {name: spec, run: 'sh spec/check.sh'}` after the build check via `.kogen/intents/living-spec-checked-by-every-build/protected-changes.json` (`path`, `before`, `after`), and `controls.json` listing scenarios under `unproven` with `needs` set to `.kogen/project.yaml`.
- Addressed: request acceptance commands `test -x spec/check.sh && sh spec/check.sh`, `grep -q 'tests/lifecycle.rs' spec/README.md`, and `grep -q "name: spec, run: 'sh spec/check.sh'" .kogen/project.yaml` are covered directly by the acceptance scenarios.
- Addressed: unchanged behavior and untouched files (`src/`, `Cargo.toml`, `Cargo.lock`, `Makefile`, `tests/`, contract and corpus fixtures, earlier Intents and `features/steps/`) are preserved.

## Tests
- Configured spec check registration in `.kogen/project.yaml`: scenario verifying the exact replacement line directly after the build check (scenario)
- Living spec README layout and Quint rationale: scenario verifying `spec/README.md` references `sh spec/check.sh`, `tests/lifecycle.rs`, `.kogen/models/quint-spec-replay-overhaul/model.qnt`, `cargo test`, and `quint` (scenario)
- Executable offline living specification covering 25 scenarios: scenario executing `test -x spec/check.sh && sh spec/check.sh` offline and verifying the 3 prose files, 3 feature files (7, 10, and 8 scenarios), and `spec/runner.rs` (scenario)
- Strict runner rejection of malformed features: scenario running `spec/check.sh` in an isolated copy against unexpected lines before `Feature:` and before a scenario's first step, missing `Then`, and unbound steps (scenario)
- Unchanged CLI, search, read, index, cache, and replay behavior: existing unit, contract, corpus, ranking, index, and lifecycle tests under `cargo test --locked --offline` remain green (existing)

## Feasibility
- evidence: {"id":"living-spec-observer","kind":"observer","inputs":[],"observers":["features/steps/living-spec-checked-by-every-build__steps.js"],"checks":[{"name":"good","command":"node features/steps/living-spec-checked-by-every-build__steps.js good","exit":0,"output":"living-spec observers accepted valid inputs\n"},{"name":"bad","command":"node features/steps/living-spec-checked-by-every-build__steps.js bad","exit":1,"output":"living-spec observers rejected invalid inputs\n"}]}
