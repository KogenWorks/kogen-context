# Stop releases on SHA-256 failures

Slug: context-release-lib-fail-missing-sha256
Model: not applicable — each invocation produces one checksum or fails, with no meaningful state to model.
Acceptance:
- .kogen/intents/context-release-lib-fail-missing-sha256/acceptance.feature
- features/steps/context-release-lib-fail-missing-sha256__steps.js

In `scripts/release-lib.sh`, the sourced function `sha256_of FILE` returns nonzero with stdout empty if the file is missing or unreadable or neither hash tool is on `PATH`. In the no-tool case it also prints an error on stderr. On successful hashing it returns 0 and prints exactly one line of 64 lowercase hexadecimal SHA-256 digits, without a filename. Preserve `sha256sum` when available and `shasum` in SHA-256 mode when it is the only hash tool.

Replace the apparent success with an empty checksum on hashing failure: `release_pipeline COMMIT [TAG]` must stop via the existing `fail` when `sha256_of "$BINARY"` fails. The release caller must not write artifacts and the check caller must not report success after that failure. Leave successful release and check behavior unchanged (evidence: scripts/release-lib.sh; scripts/release.sh; scripts/release-check.sh).

## Decisions
- [all repositories] No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [kogen] No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- The existing two tool choices are availability-based: `shasum` is supported when `sha256sum` is absent, not as a retry after `sha256sum` fails. (evidence: scripts/release-lib.sh) (source: request)

## Source comparison
- Addressed, wanted 1: the missing and unreadable file scenarios establish nonzero status and empty stdout; the missing-file scenario preserves `/nonexistent/file` from the 13ddbf0 reproduction. The reported apparent success with empty output is superseded.
- Addressed, wanted 2: the no-tool scenario calls `sha256_of scripts/release-lib.sh` with only `cut` and `tr` on `PATH`, as in the other 13ddbf0 reproduction. It requires nonzero status, a diagnostic on stderr and empty stdout; it does not pin the diagnostic wording.
- Addressed, wanted 3: both tool-specific success scenarios check the exact lowercase digest line and exit 0. No new tool or retry is introduced.
- Addressed, wanted 4: the pipeline scenario invokes `scripts/release-check.sh`, which uses the shared `release_pipeline` also called by `scripts/release.sh` (evidence: scripts/release-check.sh; scripts/release.sh). The check must reach checksum computation and then stop with the existing script-attributed failure rather than continue with an empty `CHECKSUM`.
- The request's three owner decisions and “Not wanted” boundary are retained in Decisions. No scope change, protected implementation edit or release redesign is needed (evidence: .kogen/project.yaml; scripts/release-lib.sh).

## Tests
- Missing and unreadable inputs fail without stdout: Reject a missing file and Reject an unreadable regular file (regression)
- Neither hash tool is available: Report missing hash tools (regression)
- Each supported hash tool produces the exact digest: Hash with sha256sum and Hash with shasum alone (integration)
- Release checksum failure stops the caller via fail: Stop the release pipeline on hash failure (regression)

## Feasibility
- This is a local shell fix. Probes confirmed the unprivileged acceptance host has `/bin/sh`, both hash tools, `cut` and `tr`; both utilities returned the same digest for the fixture bytes. The unreadable-file and restricted-PATH probes reproduced status 0 despite the underlying errors (tool and baseline probes: exit 0).
- The final scenario uses the actual check script and library, local tar and temporary Git/Rust build substitutes to reach the checksum without compiling or modifying a checkout. An early probe identified a fixture Git response that stopped before hashing; the corrected baseline probe reached the failing hasher and observed a success line with exit 0 (scenario exit 1), and the correct scratch overlay passed the same scenario (exit 0).
- evidence: {"id":"checksum-observer","kind":"observer","inputs":["features/steps/context-release-lib-fail-missing-sha256__steps.js"],"observers":["features/steps/context-release-lib-fail-missing-sha256__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-release-lib-fail-missing-sha256__steps.js good","exit":0,"output":"accepted hash and pipeline outcomes\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-release-lib-fail-missing-sha256__steps.js bad","exit":23,"output":"rejected wrong hash and pipeline outcomes\n"}]}
