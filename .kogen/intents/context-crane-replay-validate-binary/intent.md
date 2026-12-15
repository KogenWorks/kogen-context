# Validate Crane replay prerequisites

Slug: context-crane-replay-validate-binary
Model: not applicable — validation is local to one invocation and adds no persistent state.
Acceptance:
- .kogen/intents/context-crane-replay-validate-binary/acceptance.feature
- features/steps/context-crane-replay-validate-binary__steps.js

For `sh scripts/crane-replay.sh <binary>`, resolve a relative `BINARY` against the caller's working directory before checking or invoking it. With an absent path, a non-executable regular file, or a directory, exit 1, print `crane-replay.sh: <resolved-binary> is not an executable file` to stderr, and never invoke `git`. With a valid binary but `git`, `tar`, or `python3` missing from `PATH`, exit 1 and print `crane-replay.sh: <tool> is needed and was not found` to stderr before creating or initializing a repository. Each diagnostic is a single newline-terminated line.

Replace late failures for these prerequisites in `scripts/crane-replay.sh` only. Preserve the existing argument-count handling and valid replay, including the fetches, rank output and cleanup (evidence: scripts/crane-replay.sh; README.md). Do not add comments, fallbacks, options, or unrelated behavior.

## Decisions
- An absent path, a non-executable regular file, or a directory exits 1 with the resolved-binary diagnostic on stderr and never invokes `git`. (source: request)
- When `git`, `tar`, or `python3` is missing from `PATH` for a valid binary, replay exits 1 with the named-tool diagnostic on stderr before creating or initializing a repository. (source: request)
- The caller's working directory is the base for a relative argument, not the script directory or a `PATH` search; use the resolved path both for checking and for invoking the binary. (source: request)
- The bench script is the existing precedent for prerequisite checks, not a change target and not a reason to require `rg` for replay. (evidence: scripts/crane-bench.sh; scripts/crane-replay.sh; README.md) (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [kogen] No hard limits on time, size or tries: No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)

## Source comparison
- Addressed: wanted 1 and the 13ddbf0 reproducer, `sh scripts/crane-replay.sh /nonexistent/binary`, are covered by the three invalid-binary scenarios. “Reject the reported nonexistent binary” retains the literal argument and the stubbed Git boundary; the old `GIT_CALLED init -q …/repo` and `crane-replay.sh: cannot initialise a repository` are superseded by early rejection with no Git call, not accepted as desired output.
- Addressed: wanted 2 is covered by the resolved diagnostics for the relative invalid arguments and by “Invoke the relative binary from the caller directory,” which observes the absolute invocation with `request`.
- Addressed: wanted 3 is covered by the three separate missing-tool scenarios with the specific `git`, `tar`, and `python3` diagnostics. The local Git spy makes activity before refusal observable without a fetch.
- Addressed: “Not wanted” is preserved in the scope paragraph, the owner decisions are carried in Decisions, and the bench reference is precedent only. Repository check configuration and protected paths are unchanged. No requested behavior or literal is intentionally omitted.

## Tests
- Reject absent paths, non-executable regular files, and directories with the specified status and diagnostic and no Git invocation: Reject the reported nonexistent binary; Reject a non-executable regular file; Reject a directory (regression)
- Resolve a relative argument from the caller directory for validation and invocation: relative diagnostic cases and Invoke the relative binary from the caller directory (scenario)
- Reject each missing required tool with its exact diagnostic and no repository initialization: Reject missing git before repository setup; Reject missing tar before repository setup; Reject missing python3 before repository setup (scenario)

## Feasibility
- Confirmed local `/bin/sh` route, that `/nonexistent/binary` is absent, and configured Node/Cucumber (v24.21.0/13.3.0); used a recording Git stub to reproduce `init` and the repository-initialization error with replay exit 1 on the unchanged script. No GitHub access. (probes: exit 0)
- Generated one correct scratch overlay and seven single-property wrong overlays from the actual script; these are controls, not proposed production edits. (probe: exit 0)
- Verified the POSIX shell stub can strip the commit suffix from the `rev-parse` argument and return the full pinned ID. (probe: exit 0)
- evidence: {"id":"replay-observer","kind":"observer","inputs":[],"observers":["features/steps/context-crane-replay-validate-binary__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-crane-replay-validate-binary__steps.js good","exit":0,"output":"observer accepted refusal and resolved invocation\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-crane-replay-validate-binary__steps.js bad","exit":23,"output":"observer rejected wrong status, stderr, Git activity, and invocation\n"}]}
