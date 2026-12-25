# Search and read behavior

Every search and read operates on a single checkout root and never modifies any file or directory under it.

## Exact literal search

- Search finds exact, case-sensitive occurrences of `literal` across regular UTF-8 files under `root`, skipping `.git` directories/files and files containing invalid UTF-8 bytes.
- Lines are split on `\n` with optional `\r` stripped before `\n`. Each match reports repo-relative `/`-separated `path`, 1-based `line`, 1-based character `column` of the first occurrence on that line, and `text` clipped to `max_line_chars` characters.
- Default limits are `max_matches`: 100 and `max_line_chars`: 500; requests may lower them (bounds 1..100 and 1..500), and the response packet echoes the applied limits.
- When more matching lines exist than `max_matches`, `truncated` is `true`; otherwise `false`. A search with no matches succeeds with an empty `matches` array and `truncated: false`.

## Match ordering

- `"order": "path"` (the default and the order of unversioned `kogen-context search`) sorts matches by bytewise path order, then ascending line number.
- `"order": "ranked"` considers every matching line in the root, sorts by tier, then bytewise path, then ascending line number, and returns the first `max_matches` while preserving whether more matches existed in `truncated`.
- Ranking tiers, best first:
  0. Definition in a source file
  1. Call site in a source file
  2. Other reference line in a source file
  3. Non-comment line in a test file (filename token `test`, `tests`, or `spec`)
  4. Non-comment line in a generated file (under a `generated` directory or carrying `DO NOT EDIT` / `@generated` in its first 5 lines)
  5. Comment line in a source, test, or generated file (comment markers inside string literals do not mark code as a comment)
  6. Any line in another file type (documentation, data, configuration)

## Bounded reads

- Read returns lines `start` through `end` (both 1-based and inclusive) of one regular UTF-8 file inside `root`, together with canonical repo-relative `path`, `total_lines`, and each line clipped to `max_line_chars`.
- Default `max_lines` is 200 (requests may lower it within 1..200). Range validation rejects `start > end`, spans exceeding `max_lines`, and `end > total_lines` with `invalid_range` (exit 1).
- Paths escaping `root` lexically (`..` or absolute paths) or through a symbolic link are refused with `path_outside_root` (exit 1).
- Missing paths fail with `not_found`, directories with `not_a_file`, non-UTF-8 files with `not_text`, and non-directory roots with `root_not_directory` (all exit 1).

Scenarios: `features/search-and-read.feature`.
