# Fix release builds with a relative TMPDIR

Slug: context-release-lib-relative-tmpdir
Model: not applicable — the change resolves one path within a single invocation; it adds no state or lifecycle rule.
Acceptance:
- .kogen/intents/context-release-lib-relative-tmpdir/acceptance.feature
- features/steps/context-release-lib-relative-tmpdir__steps.js

In `scripts/release-lib.sh`, `release_pipeline` resolves the directory created by `mktemp -d "${TMPDIR:-/tmp}/kogen-context-release.XXXXXX"` to an absolute path immediately after creation, matching `scripts/crane-replay.sh` and `scripts/crane-bench.sh`. It uses that same directory for the rest of the pipeline and cleanup. This replaces carrying a relative `TMP` into the pipeline, where `run_cargo` changes working directory and its relative `CARGO_TARGET_DIR` points somewhere other than the location checked by `cmp`. The fix is shared by the two existing entry points. (evidence: scripts/release-lib.sh; scripts/crane-replay.sh; scripts/crane-bench.sh; scripts/release-check.sh; scripts/release.sh)

When `TMPDIR` names an existing directory relative to the invocation directory, `sh scripts/release-check.sh` exits 0, prints a stdout line beginning `release check passed:`, and removes its temporary directory from the supplied directory on exit, leaving the parent intact. With a valid local `<tag>` and the same kind of `TMPDIR`, `sh scripts/release.sh <tag>` exits 0 and creates the executable `kogen-context-<tag>-<platform>` and its `SHA256SUMS` with the binary's digest under `target/kogen-context-release/<tag>/`. Preserve the existing check of HEAD, release from the local tag, two-build comparison, version checks, offline corpus test, checksum format and artifact location. Only the shared temporary-directory handling changes in production. (evidence: scripts/release-lib.sh; scripts/release-check.sh; scripts/release.sh)

## Decisions
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution: Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)

## Source comparison
- Addressed, Wanted 1: the shared-pipeline contract above requires immediate absolute resolution of the newly created `TMP` and retains use of the same directory. The scope matches the two Crane scripts. (evidence: scripts/release-lib.sh; scripts/crane-replay.sh; scripts/crane-bench.sh)
- Addressed, Wanted 2 and 4: “Check HEAD with a relative TMPDIR” in `acceptance.feature` runs the reported `TMPDIR=reltmp sh scripts/release-check.sh` input with `reltmp` already present. The reported failure at `5e0f3b68f56bf83d81e2cb90ffc74909eb21b3cb` (exit 1, builds differ) is superseded by status 0, the success prefix, and verified cleanup inside `reltmp`. (evidence: scripts/release-check.sh; scripts/release-lib.sh)
- Addressed, Wanted 3: “Build a local tag with a relative TMPDIR” runs the tagged entry point with the same relative input and verifies status 0, the binary's location and its checksum manifest. (evidence: scripts/release.sh; scripts/release-lib.sh)
- Addressed, Decisions and Not wanted: all three owner decisions and the no-comments, no-fallbacks, no-options restriction are retained above. No requested outcome is omitted, no protected edit is needed, and the configured checks and existing checksum coverage remain. (evidence: .kogen/project.yaml; tests/release_checksum.rs)

## Tests
- Check HEAD with relative TMPDIR through the shared release pipeline, with success output and cleanup of its temporary directory: Check HEAD with a relative TMPDIR (regression)
- Build a local tag with relative TMPDIR and produce the executable and its checksum in the tag's release directory: Build a local tag with a relative TMPDIR (regression)

## Feasibility
- The unchanged release-check command reproduced the supplied exit 1 and exact historical diagnostic; its temp parent was empty afterward. On a scratch copy of the real project, both commands succeeded with immediate absolute resolution, the check reported its expected prefix, and the tagged command wrote the expected files. These probes ran on Linux x86-64; other supported hosts were not probed.
- The Cucumber scenarios run the candidate scripts with real `sh`, Git, `mktemp`, tar, Cargo and Rust, using a local dependency-free fixture with the project's pinned toolchain and a corpus test that executes the supplied binary. The historical checkout itself is not required by acceptance, and the test tags and commits are confined to the fixture. The `mktemp` trace delegates to the actual tool and records the created directory. The focused tagged scenario passed with the correct scratch overlay. (evidence: rust-toolchain.toml; scripts/release-lib.sh; .kogen/project.yaml)
- evidence: {"id":"relative-release-observer","kind":"observer","inputs":["features/steps/context-release-lib-relative-tmpdir__steps.js"],"observers":["features/steps/context-release-lib-relative-tmpdir__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-release-lib-relative-tmpdir__steps.js good","exit":0,"output":"accepted status, stdout, cleanup and release artifacts\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-release-lib-relative-tmpdir__steps.js bad","exit":23,"output":"rejected bad status, stdout, cleanup and release artifacts\n"}]}
