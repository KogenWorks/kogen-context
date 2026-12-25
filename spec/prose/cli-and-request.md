# CLI and request contract

`kogen-context` exposes four subcommands: `search`, `read`, `request`, and `version`, plus `help` (`--help`, `-h`).

## Subcommands and exit codes

- `kogen-context version` prints one line (`kogen-context <version> (development build)` outside release builds) to stdout, leaves stderr empty, and exits 0. Extra arguments fail with exit 2.
- `kogen-context --help`, `-h`, and `help` print usage listing `search`, `read`, `request`, and `version` to stdout, leave stderr empty, and exit 0.
- `kogen-context search ROOT LITERAL` and `kogen-context read ROOT PATH START END` print one compact JSON object followed by `\n` to stdout on success (exit 0). On failure they write a compact JSON error object to stderr, keep stdout empty, and exit 2 for usage errors or 1 for operational refusals.
- Usage refusals for unknown commands name the unknown token; arity refusals for `search` and `read` name the command and expected argument count. An empty search literal is refused with exit 2.

## Version 1 JSON request envelope

`kogen-context request` takes no additional arguments and reads at most 1 MiB (1,048,576 bytes) from standard input.

- Every outcome, success or refusal, is exactly one compact JSON object on stdout terminated by `\n`, carrying `"version":1`. Standard error is always empty.
- Exit status is 0 on success, 2 for `invalid_request` or `unsupported_version`, and 1 for any other error code.
- Input larger than 1 MiB is refused with `invalid_request` (exit 2) without echoing input bytes.
- Validation order is fixed:
  1. Valid UTF-8 containing a single JSON object with no duplicate keys or trailing content; otherwise `invalid_request` (`request is not one valid JSON object`).
  2. `"version"` must be the exact JSON integer `1` (not missing, string, float, or another integer); otherwise `unsupported_version` (`request version must be 1`), taking precedence over schema errors.
  3. Version 1 request schema: `operation` (`"search"` or `"read"`), allowed top-level members, `limits` object and allowed limit names, then field values (`root`, `limits.max_line_chars`, then search fields `order`, `literal`, `limits.max_matches` or read fields `path`, `start`, `end`, `limits.max_lines`).
- Schema refusals start with `request does not match the version 1 request schema: `, name the first offending field (and accepted bounds for out-of-range limits), and never echo request values such as `root` or `literal`.

Scenarios: `features/cli-and-request.feature`.
