# Reject an empty check command list

Slug: context-check-sh-reject-no-args
Model: not applicable — each invocation is independent and introduces no persistent state.
Acceptance:
- .kogen/intents/context-check-sh-reject-no-args/acceptance.feature
- features/steps/context-check-sh-reject-no-args__steps.js

When `sh scripts/check.sh` receives no command arguments, replace the empty summary, missing-file diagnostic, and successful exit with one newline-terminated `usage: scripts/check.sh COMMAND...` line on stderr, empty stdout, and exit status 2. Preserve the existing behavior for nonempty command lists. No temporary directory created by `scripts/check.sh` remains after exit in either the 0-argument or passing/failing cases.

Only `scripts/check.sh` needs a production change. Preserve `make check` and the configured project checks. Add no comments, fallbacks, options, or unrelated changes.

## Decisions
- No temporary directory created by `scripts/check.sh` remains after exit in either the 0-argument or passing/failing cases. (source: request)
- Preserve the existing blank separator between the failing command output and the summary; nonempty invocation behavior is unchanged. (decision: D1, round 1) (evidence: scripts/check.sh; Makefile) (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution: Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. (source: request)

## Source comparison
- Superseded: the reported empty-invocation behavior at `30272c1` (empty summary heading on stdout, missing `summary` on stderr, and exit 0) becomes a usage refusal. Wanted 1 and the literal diagnostic are addressed by “No commands.”
- Addressed: Wanted 2 and 3 are covered by “One passing command” and “One passing and one failing command.” They use the supplied shell invocations and require the listed output lines in order and the specified exit statuses. The mixed case retains the existing blank separator from `scripts/check.sh`.
- Addressed: Wanted 4 is checked in all three scenarios after the shell exits. The scope paragraph reflects “Not wanted”; the three supplied owner decisions are retained above. No requested behavior is omitted or conflicts with this contract.

## Tests
- Empty invocation reports usage on stderr only and exits 2: No commands (regression)
- Successful invocation reports the passing summary on stdout with no stderr: One passing command (scenario)
- Mixed invocation reports the failed command output above the ordered summary and exits 1: One passing and one failing command (scenario)
- No created temporary directory remains after exit: all three acceptance scenarios (integration)

## Feasibility
- The unchanged script reproduced the empty-invocation defect; direct runs showed the expected nonempty outputs, including the blank line in the mixed case. On this macOS host, bare `mktemp -d` did not place the directory under the child’s `TMPDIR`. The step fixture delegates to real `mktemp` with an explicit isolated template for that form so that it can observe leftovers before teardown. (baseline probe: exit 1 from the location check)
- Node and the configured Cucumber tooling are available through the runner environment. The focused passing and mixed scenarios each passed with the configured Cucumber wildcard loader on the unchanged script. (tool and scenario probes: exit 0)
- Generated and bounded the correct and wrong scratch overlays in `controls.json`. The separate observer probe accepted the cleaned fixture and rejected an otherwise identical fixture with a leftover directory. (generation and observer probes: exit 0)
- evidence: {"id":"check-cleanup-observer","kind":"observer","inputs":[],"observers":["features/steps/context-check-sh-reject-no-args__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-check-sh-reject-no-args__steps.js good","exit":0,"output":"observer accepted the result and cleanup\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-check-sh-reject-no-args__steps.js bad","exit":1,"output":"observer rejected the leaked directory\n"}]}
