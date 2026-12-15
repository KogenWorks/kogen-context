# Preserve Crane benchmark diagnostics

Slug: context-crane-bench-preserve-diagnostic-escapes
Model: not applicable — prerequisite checks are local to a single invocation and introduce no persistent state.
Acceptance:
- .kogen/intents/context-crane-bench-preserve-diagnostic-escapes/acceptance.feature
- features/steps/context-crane-bench-preserve-diagnostic-escapes__steps.js

For `sh scripts/crane-bench.sh BINARY`, preserve literal backslashes in failure diagnostics under POSIX `/bin/sh`, including dash. Invalid `BINARY` takes precedence over missing tools: exit 1 and write the single newline-terminated line `crane-bench.sh: <resolved-binary> is not an executable file` to stderr. A valid `BINARY` is an executable regular file. Resolve relative arguments against the caller's working directory, including the empty argument, by prefixing `<cwd>/`; leave absolute paths as supplied.

With a valid `BINARY` but any one of `git`, `rg`, `tar`, or `python3` absent from `PATH`, exit 1 and print the single newline-terminated line `crane-bench.sh: <tool> is needed and was not found` on stderr without cloning or writing outside the temporary directory. Change only these behaviors in `scripts/crane-bench.sh`; keep existing argument-count handling and benchmark behavior. Add no comments, fallbacks, options, or unrelated changes.

## Decisions
- Failure diagnostics preserve literal path bytes rather than interpreting backslash escapes. (evidence: scripts/crane-bench.sh) (source: request)
- An empty argument or non-executable path fails with exit 1 and the executable-file diagnostic even if a required tool is unavailable; a relative path is reported with the caller's directory prefix. (evidence: scripts/crane-bench.sh) (source: request)
- A missing required tool (`git`, `rg`, `tar`, or `python3`) with a valid executable BINARY still fails with exit 1 and prints `crane-bench.sh: <tool> is needed and was not found` on stderr without cloning or writing outside the temporary directory. (source: request)
- Keep the existing argument-count handling and benchmark operation; add no comments, fallbacks, or options. (evidence: scripts/crane-bench.sh; README.md) (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files: No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules come before extracting a library: Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)
- [kogen] No hard limits on time, size or tries: No hard limits on time, size or tries anywhere in Kogen; only soft targets. Reason: a limit that suits a small repository blocks a large one. Decided by Almir in chat on 10 Dec 2026. (source: request)

## Source comparison
- Addressed: Wanted 1 and the `007e2de` reproducer are covered by “Preserve the backslash in the reported missing binary,” which passes the literal argument through `sh` and compares stderr byte for byte. The split stderr line described in the Problem is superseded by the single line in the scenario.
- Addressed: Wanted 2 is covered by “Reject an invalid binary before the missing tool,” pairing each invalid argument with each missing tool. The Problem's tool-first precedence is superseded by the executable-file refusal specified above.
- Addressed: Wanted 3 is covered by “Reject a missing tool with a valid binary without fetching Crane or writing outside TMPDIR,” including each tool's exact diagnostic and a local observer for Git transfer attempts and writes outside the subprocess's temporary directory within the isolated fixture.
- Addressed: “Not wanted” is reflected in the scope paragraph, and the three owner decisions are carried above. No requested behavior is omitted; the benchmark and project checks remain in scope only as existing behavior to preserve.

## Tests
- Preserve a literal backslash and the single stderr line at exit 1: Preserve the backslash in the reported missing binary (regression)
- Refuse each specified invalid argument ahead of any absent benchmark tool: Reject an invalid binary before the missing tool (regression)
- Refuse each absent required tool with a valid binary and no clone, fetch or writes outside the temporary directory: Reject a missing tool with a valid binary without fetching Crane or writing outside TMPDIR (integration)

## Feasibility
- The shaping host's `/bin/sh` finds builtin `pwd` under a restricted PATH and expands backslash escapes with `echo`. Node and Cucumber are available through the configured runner variables. (probe: exit 0)
- The focused reproduction observed the line break in the original diagnostic. An unrelated globally loaded hook initially collided with a generic World field; the step state now namespaces that field. The same focused scenario passed with the final steps and a scratch correction using the configured wildcard loader. (probes: exit 1 and exit 0)
- Generated the correct and single-fault scratch overlays in `controls.json`; the overlays are not production edits. (probe: exit 0)
- evidence: {"id":"benchmark-refusal-observer","kind":"observer","inputs":[],"observers":["features/steps/context-crane-bench-preserve-diagnostic-escapes__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-crane-bench-preserve-diagnostic-escapes__steps.js good","exit":0,"output":"accepted exact refusal and unchanged fixture\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-crane-bench-preserve-diagnostic-escapes__steps.js bad","exit":23,"output":"rejected wrong status, stderr, Git transfer and outside write\n"}]}
