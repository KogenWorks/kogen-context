Feature: Ranking reads comment markers inside multi-line literals as text

  This feature covers ranked searches of Rust raw strings and JavaScript and
  TypeScript template strings that span lines. A comment marker inside such a
  literal is text, a comment after its closing delimiter is a comment, and an
  ordinary single-line literal keeps outranking a leading comment. The default
  path order and the Go and Python multi-line handling stay as they are.

  Scenario: A comment marker inside a multi-line Rust raw string is text in a.rs
    Given rank-multiline-literal-comments: a file "a.rs" containing the lines:
      """
      // spin
      const S: &str = r#"a
      b // spin"#;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.rs:3:6" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.rs:3:6, a.rs:1:4" and truncated is false

  Scenario: A comment marker inside a multi-line JavaScript template string is text in a.js
    Given rank-multiline-literal-comments: a file "a.js" containing the lines:
      """
      // spin
      const s = `a
      b // spin`;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.js:3:6" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.js:3:6, a.js:1:4" and truncated is false

  Scenario: A comment marker inside a multi-line TypeScript template string is text in a.ts
    Given rank-multiline-literal-comments: a file "a.ts" containing the lines:
      """
      // spin
      const s = `a
      b // spin`;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.ts:3:6" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.ts:3:6, a.ts:1:4" and truncated is false

  Scenario: A comment after the closing delimiter of a multi-line Rust raw string ranks below live code in a.rs
    Given rank-multiline-literal-comments: a file "a.rs" containing the lines:
      """
      // spin
      const S: &str = r#"a
      b"#; // spin
      let a = spin;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.rs:4:9" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.rs:4:9, a.rs:1:4, a.rs:3:9" and truncated is false

  Scenario: A comment after the closing delimiter of a multi-line JavaScript template string ranks below live code in a.js
    Given rank-multiline-literal-comments: a file "a.js" containing the lines:
      """
      // spin
      const s = `a
      b`; // spin
      let a = spin;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.js:4:9" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.js:4:9, a.js:1:4, a.js:3:8" and truncated is false

  Scenario: A comment after the closing delimiter of a multi-line TypeScript template string ranks below live code in a.ts
    Given rank-multiline-literal-comments: a file "a.ts" containing the lines:
      """
      // spin
      const s = `a
      b`; // spin
      let a = spin;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.ts:4:9" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.ts:4:9, a.ts:1:4, a.ts:3:8" and truncated is false

  Scenario: An ordinary single-line literal containing a comment marker outranks the leading comment in a.rs
    Given rank-multiline-literal-comments: a file "a.rs" containing the lines:
      """
      // spin
      const S: &str = "a // spin";
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.rs:2:23" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.rs:2:23, a.rs:1:4" and truncated is false

  Scenario: An ordinary single-line literal containing a comment marker outranks the leading comment in a.js
    Given rank-multiline-literal-comments: a file "a.js" containing the lines:
      """
      // spin
      const s = `a // spin`;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.js:2:17" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.js:2:17, a.js:1:4" and truncated is false

  Scenario: An ordinary single-line literal containing a comment marker outranks the leading comment in a.ts
    Given rank-multiline-literal-comments: a file "a.ts" containing the lines:
      """
      // spin
      const s = `a // spin`;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.ts:2:17" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.ts:2:17, a.ts:1:4" and truncated is false

  Scenario: A line starting with an asterisk inside a multi-line template string is text
    Given rank-multiline-literal-comments: a file "a.js" containing the lines:
      """
      // spin
      const s = `a
       * spin
      `;
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.js:3:4" and truncated is true

  Scenario: The default order stays path then line for a multi-line Rust raw string
    Given rank-multiline-literal-comments: a file "a.rs" containing the lines:
      """
      // spin
      const S: &str = r#"a
      b // spin"#;
      """
    When rank-multiline-literal-comments: I run a search for "spin" in the default order
    Then rank-multiline-literal-comments: the matches are "a.rs:1:4, a.rs:3:6" and truncated is false

  Scenario: A comment marker inside a multi-line Go raw string is still text
    Given rank-multiline-literal-comments: a file "a.go" containing the lines:
      """
      // spin
      s := `a
      b // spin`
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.go:3:6" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.go:3:6, a.go:1:4" and truncated is false

  Scenario: A comment marker inside a multi-line Python triple-quoted string is still text
    Given rank-multiline-literal-comments: a file "a.py" containing the lines:
      """
      # spin
      s = '''a
      b # spin'''
      """
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-multiline-literal-comments: the matches are "a.py:3:5" and truncated is true
    When rank-multiline-literal-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-multiline-literal-comments: the matches are "a.py:3:5, a.py:1:3" and truncated is false
