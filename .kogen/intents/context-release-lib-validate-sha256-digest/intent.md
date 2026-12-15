# Validate release SHA-256 digests

Slug: context-release-lib-validate-sha256-digest
Model: not applicable — each invocation validates one tool result independently; there is no state to model.
Acceptance:
- .kogen/intents/context-release-lib-validate-sha256-digest/acceptance.feature
- features/steps/context-release-lib-validate-sha256-digest__steps.js

`sha256_of FILE` is a shell function sourced from `scripts/release-lib.sh`. Replace its unchecked space-delimited extraction with validation of the first whitespace-delimited field of the selected SHA-256 tool's stdout. If the field is absent or not exactly 64 ASCII hexadecimal digits (`0–9`, `A–F`, `a–f`), return nonzero with stdout empty, even if the tool exited 0. For a valid first field, return 0 and print exactly the 64 lowercase digits and a terminating newline, without the separator, filename or `-`. The selected tool's output is checked for format, not recomputed.

Scope is `sha256_of`. Preserve file hashing, including filenames containing backslashes, the existing choice of hash tool and propagation of tool failures. No changes to the release callers or artifact formats are needed; the shared pipeline already treats a nonzero result as a checksum failure. (evidence: scripts/release-lib.sh; scripts/release.sh; scripts/release-check.sh; tests/release_checksum.rs)

## Decisions
- [all repositories] No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution. Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. (source: request)
- `sha256_of` exits non-zero and prints nothing on stdout when the SHA-256 tool produces output whose first field is not exactly 64 hexadecimal digits (including empty output or non-hex text). (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. Preserve selection of `sha256sum` when available and `shasum -a 256` when it is not; do not retry an invalid or failed result with another tool. (evidence: scripts/release-lib.sh) (source: request)

## Source comparison
- Addressed, wanted 1: the invalid-field scenarios cover the reported `30272c1` reproduction at `scripts/release-lib.sh:23-33` with a successful shim printing `not-a-hash -`, as well as empty stdout, a non-hex letter at the correct width, and adjacent widths. The reported status 0 and non-digest stdout are superseded by a nonzero result and no stdout.
- Addressed, wanted 2: the uppercase and mixed-case scenarios cover whitespace before `-` and a filename, respectively, and assert the exact lowercase line and successful status.
- Addressed, wanted 3: the real-tool backslash scenario preserves the behavior also covered by `checksum_of_filename_with_backslash`. The scope paragraph preserves tool selection and existing release behavior. (evidence: tests/release_checksum.rs; scripts/release-lib.sh; scripts/release.sh; scripts/release-check.sh)
- Addressed, Decisions and Not wanted: all three owner decisions and the scope restrictions are retained above. The implementation path is not protected; no contract behavior is omitted. (evidence: .kogen/project.yaml; scripts/release-lib.sh)

## Tests
- Reject absent or malformed first fields with nonzero status and empty stdout: the reported non-digest regression and the empty, non-hex, short and long scenarios (regression)
- Normalize an uppercase or mixed-case first field and discard the whitespace and remaining fields: the uppercase dash and mixed-case tab/filename scenarios (integration)
- Preserve valid hashes of files whose names contain a backslash: Keep hashing a filename containing a backslash and the existing checksum_of_filename_with_backslash test (evidence: tests/release_checksum.rs) (existing)

## Feasibility
- `/bin/sh`, Node v24.21.0 and Cucumber 13.3.0 are available on the shaping host. Both real hash tools print the same digest followed by two spaces and `-` for stdin, and both prefix the digest with a backslash when given the backslash filename as an operand directly. The unchanged helper hashes that filename correctly. (tool and output probes: exit 0)
- The reported shim reproduced `rc=0 stdout=not-a-hash` on the unchanged tree. A targeted Cucumber run on a scratch proof overlay passed the tab-separated `shasum` result and real backslash filename cases. The controls artifact contains scratch-only overlays of the one production file. (reproduction, targeted acceptance and artifact generation probes: exit 0)
- The same observer used by the scenarios accepted known-good exits and stdout and rejected each known-bad outcome independently. (observer probes: exits 0 and 23)
- evidence: {"id":"sha256-outcome-observer","kind":"observer","inputs":["features/steps/context-release-lib-validate-sha256-digest__steps.js"],"observers":["features/steps/context-release-lib-validate-sha256-digest__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-release-lib-validate-sha256-digest__steps.js good","exit":0,"output":"accepted exact checksum outcomes\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-release-lib-validate-sha256-digest__steps.js bad","exit":23,"output":"rejected wrong checksum outcomes\n"}]}
