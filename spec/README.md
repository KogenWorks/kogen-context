# kogen-context specification

`kogen-context` is a standalone, read-only CLI for coding agents. Given a directory root and either an exact literal or a file line range, it returns deterministic, bounded JSON packets without ever modifying the inspected checkout.

## Structure

- [CLI and request contract](prose/cli-and-request.md) — subcommands, exit statuses, version 1 JSON envelope, size cap, schema validation order, non-disclosure.
- [Search and read behavior](prose/search-and-read.md) — exact case-sensitive search, bytewise path order vs ranked order, truncation and limits, bounded inclusive reads, path-escape and non-text refusals.
- [Search index and cache lifecycle](prose/index-and-cache.md) — per-user Git commit index and tree snapshot, cache path guards, working-tree overlay, racy timestamp window, self-repair, fallback, and pruning.
- `features/` — 25 executable Gherkin scenarios run against the real `kogen-context` binary by `spec/runner.rs`:
  - `features/cli-and-request.feature`
  - `features/search-and-read.feature`
  - `features/index-and-cache.feature`
- `runner.rs` — zero-dependency Rust runner compiled with `rustc` against the freshly built `kogen-context` binary.
- `check.sh` — builds `spec/runner.rs` when needed, builds `kogen-context` with `cargo build --locked --offline --bin kogen-context`, and executes every `.feature` scenario offline in isolated temporary directories.

## Running

```sh
sh spec/check.sh
```

## Why no separate Quint model

`spec/check.sh` does not run a separate Quint model. The maintained index lifecycle model under `.kogen/models/quint-spec-replay-overhaul/model.qnt` is already replayed against the real binary by `tests/lifecycle.rs` during `cargo test`, and the executable Gherkin scenarios cover the remaining cache-inside-checkout guard without adding Quint startup latency or requiring `quint` during direct check reruns.

## Scope and boundaries

- Executable Gherkin scenarios verify observable CLI stdout, stderr, exit codes, checkout immutability, ranking order, and cache side effects against the real compiled binary.
- Release build reproducibility scripts (`scripts/release.sh`, `scripts/release-check.sh`) and network ranking/benchmark replays (`scripts/crane-replay.sh`, `scripts/crane-bench.sh`) are outside this fast check because they run full release builds or network fetches.
