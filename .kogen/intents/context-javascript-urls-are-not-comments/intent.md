# Rank JavaScript single-quoted URLs as code

Slug: context-javascript-urls-are-not-comments
Model: not applicable — the change is a stateless classification of one line of text
Acceptance:
- .kogen/intents/context-javascript-urls-are-not-comments/acceptance.feature
- features/steps/context-javascript-urls-are-not-comments__steps.js

In `src/rank.rs`, the scan that decides whether a matching line is a comment tracks double-quoted strings (and backtick template text in JavaScript and TypeScript) but not single-quoted strings in JavaScript and TypeScript. So `const url = 'https://example.test'; render();` is read as code followed by a real `//` comment, the call to `render` is lowered to the comment tier, and a ranked search for `render` with `max_matches` 1 returns the call in `app.test.js` instead of the call in `main.js`.

After this change, in a JavaScript or TypeScript file (extensions `js`, `mjs`, `cjs`, `jsx`, `ts`, `mts`, `cts`, `tsx`), the text of a single-quoted string that opens before the literal is a string: a backslash escapes the next character and an unescaped single quote closes it. A `//` inside such a string is not a comment marker, so `render();` after a single-quoted URL is a call in a source file and ranks above a call in a test file, both with `max_matches` 1 and without truncation. An escaped quote (`\'`) does not close the string, so it does not create a false comment. A `//` outside any string, including a real `//` comment after the closing single quote, still makes the line a comment.

Out of scope and unchanged: single quotes in every other language (for example Go, Rust lifetimes, PHP, Lua), ranking tiers and their order, path ordering, the set of matches, match columns and the packet schema.

## Decisions
- In JavaScript and TypeScript files a single-quoted string opened before the literal is a string (backslash escapes the next character, an unescaped single quote closes it); a `//` inside it does not make the line a comment. (constraint: ranking tiers, path ordering and packet schema unchanged) (evidence: src/rank.rs) (source: request)
- A `//` outside any string, including a real comment after the closing quote, keeps the line a comment. (constraint: actual `//` comments after a closing quote remain comments) (evidence: src/rank.rs) (source: request)
- The change is made in the existing JavaScript-family flag of `in_comment`, the scan used for `//` markers, which already selects `js`, `mjs`, `cjs`, `jsx`, `ts`, `mts`, `cts` and `tsx` for backtick handling; other extensions keep their current scan. No new option or fallback is added. (constraint: existing language behavior preserved) (evidence: src/rank.rs) (source: request)
- Lines are classified one at a time, so a string opened on an earlier line is not tracked. (evidence: src/rank.rs) (assumption: multi-line strings are left unchanged because the classifier sees one line at a time; confirm this is wanted) (source: request)
- Acceptance runs the built `kogen-context request` with a ranked search over temporary files and observes the returned `path:line` order, because the comment and call tiers are observable only through the ranked order. (evidence: src/rank.rs; features/steps/rank-javascript-template-string-comment-markers__steps.js) (source: request)
- A scratch copy of the correct change passed all six acceptance scenarios, the full `cargo test --locked --offline` run and `cargo test --bin kogen-context rank`; each of three wrong variants failed exactly one scenario. (evidence: src/rank.rs) (assumption: results came from a scratch copy run by the shaper, not from Kogen's readiness) (source: request)

## Source comparison
- Addressed: a call after a single-quoted URL in `main.js`/`main.ts` ranks above a test-file call, with `max_matches` 1 and with 20 (scenarios 1-3).
- Addressed: an escaped quote does not create a false comment (scenario 4); a real `//` comment after a closing quote stays a comment (scenario 5).
- Preserved: other languages keep their current scan (scenario 6); path ordering and the packet schema are untouched.
- Not wanted and not added: comments, fallbacks, options.

## Tests
- A call after a single-quoted URL is a call, a `//` inside or after an escaped quote is not a comment, a real `//` after the closing quote is a comment, and Go single quotes are unchanged: extend the `comments` unit test in `src/rank.rs` (unit)
- The ranked order of a real search reflects these rules, including the truncated and untruncated cases and TypeScript: the acceptance scenarios run `kogen-context request` offline (scenario)
- Path ordering, schema and other languages stay as they are: the existing `cargo test --locked --offline` suite (existing)

## Feasibility
- none
