# Reject empty check command arguments

Slug: context-check-sh-reject-empty-command
Model: not applicable — validation is local to one invocation and introduces no persistent state.
Acceptance:
- .kogen/intents/context-check-sh-reject-empty-command/acceptance.feature
- features/steps/context-check-sh-reject-empty-command__steps.js

`sh scripts/check.sh` takes one shell command per argument. If any argument is empty or made up only of spaces, reject the entire invocation before running any command. Match the existing no-argument response: exit 2, empty stdout, and exactly `usage: scripts/check.sh COMMAND...` followed by a newline on stderr. Do not count blank arguments as passing checks.

For valid arguments retain the existing command execution and reporting, including the ordered `check summary:`, `PASS` and `FAIL` lines, the `== FAIL` header and blank separator in the mixed result, and the existing exit statuses and output streams. Only `scripts/check.sh` needs a production change. Keep the Makefile entry point and configured checks unchanged. Add no comments, no fallbacks, no options, and nothing beyond the requested outcomes.

## Decisions
- No commands run if any argument is empty or only spaces; the empty-directory counterexample must leave no file `ran`. (source: request)
- The usage refusal has empty stdout and exactly one newline-terminated usage line on stderr. Preserve the existing refusal for an invocation with no arguments. (evidence: scripts/check.sh) (source: request)
- Valid command results and the `make check` entry point stay unchanged. (evidence: scripts/check.sh; Makefile; .kogen/project.yaml) (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [all repositories] Commits carry his real identity and are signed by a plain git commit; no AI attribution: Every commit is authored as Almir Sarajcic (no diacritics), signed with his GitHub-enrolled GPG key, and shows Verified on GitHub. A plain git commit does the signing (commit.gpgsign set in every checkout on every host); no special flags, no amend, re-sign or rewrite workarounds. No AI or Claude attribution, ever. (source: request)
- [kogen] No hard limits on time, size or tries: No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)

## Source comparison
- Addressed: Wanted 1 maps to the no-argument run in “Existing no-argument, passing and mixed results stay unchanged” and to “An empty command argument is a usage error.” The trailing space in `sh scripts/check.sh ` adds no argument; the quoted empty operand from the report is separately exercised. Both require the exact usage line, newline, stream and status.
- Superseded: main `bfe8fbc` reported `PASS ` and `rc=0` for `sh scripts/check.sh ''; echo rc=$?`, and `PASS    ` then `PASS true` for `sh scripts/check.sh '   ' true`. The corresponding acceptance scenarios verify usage only and observe the script exit directly rather than printing `rc=$?`. The no-argument behavior from `dc547fb` stays.
- Addressed: Wanted 2 maps to “A trailing spaces-only command is a usage error” and “A trailing empty command prevents earlier commands from running.” They require the same refusal and check that the empty-directory example leaves no `ran` file.
- Addressed: Wanted 3 maps to the passing and mixed runs in “Existing no-argument, passing and mixed results stay unchanged.” They preserve the supplied commands, output lines in order including the blank line, and exit statuses.
- Addressed: Not wanted and all four supplied owner decisions are retained in the scope and Decisions. No requested outcome is omitted or conflicts with this contract.

## Tests
- No command arguments remain a usage error: Existing no-argument, passing and mixed results stay unchanged (scenario)
- Empty and spaces-only command arguments are a usage error in any position: An empty command argument is a usage error, A leading spaces-only command is a usage error, and A trailing spaces-only command is a usage error (regression)
- Validation prevents earlier command side effects: A trailing empty command prevents earlier commands from running (regression)
- Valid passing and mixed invocations retain their observable reporting and status: Existing no-argument, passing and mixed results stay unchanged (scenario)

## Feasibility
- Direct invocations in isolated directories reproduced both reported false passes, the trailing spaces-only false pass, and creation of `ran`; no-argument, passing and mixed runs matched the preserved outputs. The configured Node and Cucumber paths are available. (baseline probe: exit 0, 0.8 s)
- The configured Cucumber runner reached the side-effect assertion, observing `ran` present on the unchanged script; the focused mixed case passed. The same protected observer accepted the good fixture and rejected its side-effect-only counterexample. (focused probe: exit 0, 48.1 s)
- Generated the bounded scratch control overlays and confirmed that the good fixture rejects trailing spaces while the late-validation fixture emits usage but leaves `ran`. (generation probes: exit 0)
- evidence: {"id":"check-result-observer","kind":"observer","inputs":[],"observers":["features/steps/context-check-sh-reject-empty-command__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-check-sh-reject-empty-command__steps.js good","exit":0,"output":"accepted usage without ran\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-check-sh-reject-empty-command__steps.js bad","exit":1,"output":"rejected usage with ran\n"}]}
