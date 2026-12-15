# Reject dot release tags and preserve escapes

Slug: context-release-reject-dot-tags-escapes
Model: not applicable — validation and diagnostic output are local to one invocation and do not change persistent state.
Acceptance:
- .kogen/intents/context-release-reject-dot-tags-escapes/acceptance.feature
- features/steps/context-release-reject-dot-tags-escapes__steps.js

For `sh scripts/release.sh TAG`, keep the existing `[A-Za-z0-9._-]+` tag-name rule but also reject the two reserved path components `.` and `..`. Refuse invalid tags before `git rev-parse`, with exit 1, empty stdout, and `release.sh: tag name must match [A-Za-z0-9._-]+: <TAG>` followed by a newline on stderr. Print the supplied tag literally under POSIX `/bin/sh`, including dash; the supplied backslash escape reproducer must produce one line, not two. Valid tags still proceed to the existing Git tag lookup, whose missing-tag diagnostic remains `release.sh: no such tag: <TAG>` followed by a newline on stderr. (evidence: scripts/release.sh)

In the sourced `scripts/release-lib.sh`, `fail()` takes a message argument and must use `printf '%s: %s\n'` with the caller's `SCRIPT` and that message as data. It writes only the script-prefixed literal diagnostic (including backslashes and a leading `-n`) and its terminating newline to stderr and exits 1. This replaces escape-interpreting output at the two affected sites, not any other release behavior. Keep the existing tests passing. Production scope is the two release scripts named above; no comments, no fallbacks, no options, nothing beyond the requested outcomes. (evidence: scripts/release.sh; scripts/release-lib.sh; scripts/release-check.sh; .kogen/project.yaml)

## Decisions
- Both reserved dot tags exit 1 with the tag-name validation message on stderr without running `git rev-parse`. (evidence: scripts/release.sh) (source: request)
- The invalid tag's backslash escape prints literally in a single stderr line; `fail()` prints with `printf '%s: %s\n'` so messages containing backslashes or starting with `-n` appear literally on stderr. (evidence: scripts/release.sh; scripts/release-lib.sh) (source: request)
- Keep valid-tag lookup behavior and retain existing tests and configured checks. (evidence: scripts/release.sh; .kogen/project.yaml; tests/release_checksum.rs) (source: request)
- No comments, no fallbacks, no options, nothing beyond the outcomes above. (source: request)
- [all repositories] No AGENTS.md or GEMINI.md files. Decided by Almir in chat on 11 Dec 2026. (source: request)
- [all repositories] Reusable modules inside a codebase come before extracting a library. Decided by Almir in chat on 10 Dec 2026. (source: request)

## Source comparison
- Addressed: Wanted 1 and the dot-tag report on `00813bc` map `sh scripts/release.sh '.'` and `sh scripts/release.sh '..'` to the two dot scenarios, which check the exact refusal and no Git `rev-parse`; the reported `no such tag` result for `..` is superseded.
- Addressed: Wanted 2 and the `sh scripts/release.sh 'bad\ntag'` reproduction map to “Reject a backslash in a tag without expanding it”; its exact one-line stderr supersedes the historically split diagnostic.
- Addressed: Wanted 3 maps to the fixed format in the `fail()` contract above and the literal backslash and leading `-n` scenarios through the sourced library.
- Addressed: Wanted 4 maps to both supplied valid-tag examples in the lookup scenarios. The no-tags fixture proves that they reach Git rather than validation refusal, without requiring a release build. Existing checks and release behavior are retained, as are both owner decisions and the “Not wanted” boundary. No requested outcome is omitted.

## Tests
- Reject both reserved path components without Git rev-parse: Reject a single dot before Git and Reject a double dot before Git (regression)
- Preserve the literal invalid-tag diagnostic: Reject a backslash in a tag without expanding it (regression)
- Keep valid tags eligible for lookup: Look up a version tag and Look up a tag with mixed separators (scenario)
- Preserve literal fail diagnostics: Print a backslash escape literally through fail and Print leading -n literally through fail (regression)

## Feasibility
- `/bin/sh` on the shaping host is dash. The unchanged script reports both dot inputs as missing tags and prints the backslash reproducer on two lines; the shared `fail()` also expands it. (baseline probe: exit 0)
- The Node/Cucumber fixture runs the current scripts under `/bin/sh`, with a temporary Git boundary for the release CLI. That boundary records invocations, reports the fixture checkout root and has no tag to resolve. The focused mixed-separator case passed on the unchanged tree, and the backslash CLI case passed on the scratch correction. The correct and single-fault overlays are confined to `controls.json`. (focused and generation probes: exit 0)
- evidence: {"id":"release-diagnostic-observer","kind":"observer","inputs":[],"observers":["features/steps/context-release-reject-dot-tags-escapes__steps.js"],"checks":[{"name":"good","command":"\"$KOGEN_NODE\" features/steps/context-release-reject-dot-tags-escapes__steps.js good","exit":0,"output":"accepted exact release diagnostics and Git behavior\n"},{"name":"bad","command":"\"$KOGEN_NODE\" features/steps/context-release-reject-dot-tags-escapes__steps.js bad","exit":23,"output":"rejected wrong status, output and Git behavior\n"}]}
