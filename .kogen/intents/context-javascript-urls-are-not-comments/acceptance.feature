Feature: Ranking treats a single-quoted JavaScript string as a string

  This feature covers the ranked order of a search of JavaScript, TypeScript
  and Go files. A comment marker inside a single-quoted string, such as the
  slashes of a URL, does not make the line a comment; a real comment after the
  closing quote still ranks as a comment.

  Scenario: A call after a single-quoted URL outranks a test call when truncated
    Given context-javascript-urls-are-not-comments: a file "app.test.js" containing the lines:
      """
      render();
      """
    And context-javascript-urls-are-not-comments: a file "main.js" containing the lines:
      """
      const url = 'https://example.test'; render();
      """
    When context-javascript-urls-are-not-comments: I run a ranked search for "render" with max_matches 1
    Then context-javascript-urls-are-not-comments: the matches are at "main.js:1" in that order

  Scenario: A call after a single-quoted URL outranks a test call without truncation
    Given context-javascript-urls-are-not-comments: a file "app.test.js" containing the lines:
      """
      render();
      """
    And context-javascript-urls-are-not-comments: a file "main.js" containing the lines:
      """
      const url = 'https://example.test'; render();
      """
    When context-javascript-urls-are-not-comments: I run a ranked search for "render" with max_matches 20
    Then context-javascript-urls-are-not-comments: the matches are at "main.js:1, app.test.js:1" in that order

  Scenario: A call after a single-quoted URL outranks a test call in TypeScript
    Given context-javascript-urls-are-not-comments: a file "app.test.ts" containing the lines:
      """
      render();
      """
    And context-javascript-urls-are-not-comments: a file "main.ts" containing the lines:
      """
      const url = 'https://example.test'; render();
      """
    When context-javascript-urls-are-not-comments: I run a ranked search for "render" with max_matches 1
    Then context-javascript-urls-are-not-comments: the matches are at "main.ts:1" in that order

  Scenario: An escaped quote does not end the string or start a comment
    Given context-javascript-urls-are-not-comments: a file "a.js" containing the lines:
      """
      // spin
      const s = 'a\' // spin';
      """
    When context-javascript-urls-are-not-comments: I run a ranked search for "spin" with max_matches 20
    Then context-javascript-urls-are-not-comments: the matches are at "a.js:2, a.js:1" in that order

  Scenario: A comment after a closing single quote is still a comment
    Given context-javascript-urls-are-not-comments: a file "a.js" containing the lines:
      """
      const s = '//'; // spin
      const a = spin;
      """
    When context-javascript-urls-are-not-comments: I run a ranked search for "spin" with max_matches 20
    Then context-javascript-urls-are-not-comments: the matches are at "a.js:2, a.js:1" in that order

  Scenario: Other languages do not get single-quote handling
    Given context-javascript-urls-are-not-comments: a file "a.go" containing the lines:
      """
      // spin
      x := 'a // spin
      """
    When context-javascript-urls-are-not-comments: I run a ranked search for "spin" with max_matches 20
    Then context-javascript-urls-are-not-comments: the matches are at "a.go:1, a.go:2" in that order
