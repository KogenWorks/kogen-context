# Reject whitespace-only check commands

Slug: context-check-sh-reject-tab-only-command
Model: not applicable — validation is local to one invocation and introduces no persistent state.
Acceptance:
- .kogen/intents/context-check-sh-reject-tab-only-command/acceptance.feature
- features/steps/context-check-sh-reject-tab-only-command__steps.js

Extend `sh scripts/check.sh` argument validation to reject command arguments composed entirely of spaces, tabs or newlines, including mixtures of those characters. If any argument is blank, reject the entire invocation before running any command. Exit 2, print one newline-terminated `usage: scripts/check.sh COMMAND...` line to stderr, and leave stdout empty, with no `check summary:` line.

This replaces the false pass for whitespace-only arguments that contain a tab or newline. Keep existing no-argument, empty-argument and spaces-only rejection, as well as valid commands' execution, reports and exit statuses. Only `scripts/check.sh` needs a production change; keep `make check` and the configured checks unchanged. Add no comments, no fallbacks, no options, and nothing beyond the requested outcomes.

## Decisions
- A blank argument is a usage error for the whole invocation: it runs no command, and its output has no `check summary:` line. (source: request)
- Keep no-argument, empty-argument and spaces-only refusal, and keep valid commands' reporting and status unchanged. (evidence: scripts/check.sh) (source: request)
- Keep the existing `make check` entry point and configured checks unchanged. (evidence: Makefile; .kogen/project.yaml) (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution: Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. (source: request)
- [kogen] No hard limits on time, size or tries: No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all components] Every model call goes through kogen-executor: Every model call in every Kogen component goes through kogen-executor and its subscription sign-ins. No component other than kogen-executor calls a model provider's API or reads a provider API key. Reason: kogen-doctor was built calling OpenAI's API with a key and cannot run on any host. (source: request)

## Source comparison
- Superseded: the problem report's exit 0 and `PASS <tab>` on 7cc36b2 are the bug, not output to preserve. “A tab-only command is rejected” passes the exact arguments of `sh scripts/check.sh 'true' "$(printf '\t')"` and requires Wanted 1's exit 2, usage on stderr, and no summary. “Rejection prevents earlier commands from running” covers Wanted 1's no-command guarantee independently of the absence of a summary.
- Addressed: Wanted 2 uses the same refusal in “A newline-only command is rejected” and “A command of mixed spaces and tabs is rejected.” The newline is passed literally so shell command substitution cannot turn the case into an already-rejected empty argument.
- Addressed: Wanted 3 maps `sh scripts/check.sh 'true'` and `sh scripts/check.sh 'false'` to “A passing command keeps its report” and “A failing command keeps its report,” preserving the status, output stream and existing lines in order.
- Addressed: the scope retains “Not wanted” and Decisions retains all five supplied owner decisions. No requested behavior is omitted or conflicts with the contract.

## Tests
- Tab-only, newline-only and mixed space-and-tab command arguments return usage on stderr with status 2 and no summary: A tab-only command is rejected; A newline-only command is rejected; A command of mixed spaces and tabs is rejected (regression)
- Refusal prevents earlier commands from running: Rejection prevents earlier commands from running (regression)
- Valid commands still report success or failure with the existing statuses: A passing command keeps its report; A failing command keeps its report (scenario)
- No-argument, empty-argument and spaces-only rejection is retained: unchanged `context-check-sh-reject-empty-command` acceptance (existing)

## Feasibility
- Direct shell invocations reproduced status 0 and a passing summary for all three requested invalid arguments and confirmed the preserved status and output for passing and failing commands. (baseline probe: exit 0, 0.1 s)
- The final step observer accepted the known-good refusal and rejected a refusal with identical output and status but an earlier command side effect. (observer probe: exit 0, 0.3 s)
- The retained shell control overlays were checked in scratch: the correct overlay produced the expected results, and each wrong overlay differed on its named case. An earlier generation attempt exposed an invalid mixed-blank control and was discarded; a later scratch check corrected the expected mismatch set for the stdout control before retaining the artifact. (overlay probes: exit 0, 0.1 s; exit 1, 0.9 s; exit 0, 0.4 s)
- evidence: {"id":"check-refusal-observer","kind":"observer","inputs":[],"observers":["features/steps/context-check-sh-reject-tab-only-command__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-check-sh-reject-tab-only-command__steps.js good","exit":0,"output":"accepted refusal without side effect\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-check-sh-reject-tab-only-command__steps.js bad","exit":1,"output":"rejected refusal with side effect\n"}]}
