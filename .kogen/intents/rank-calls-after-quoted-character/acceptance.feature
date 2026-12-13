Feature: Ranking reads a double quote inside a character literal as a character

  This feature covers ranked searches of Go, Rust and C files in which a double
  quote character literal precedes the searched call. The quote does not open a
  string, so a live call ranks above a test reference and a comment ranks below
  it. Escaped character literals and Rust lifetimes keep their handling.

  Scenario: A live call after a double-quote character literal beats the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '"' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:28" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:28, a_test.go:1:1" and truncated is false

  Scenario: A live call after a double-quote character literal beats the test in Rust
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      if c == '"' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:28" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:28, a_test.go:1:1" and truncated is false

  Scenario: A live call after a double-quote character literal beats the test in C
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.c" containing the lines:
      """
      if c == '"' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.c:1:28" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.c:1:28, a_test.go:1:1" and truncated is false

  Scenario: A line comment after a double-quote character literal loses to the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '"' { // spin()
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.go:1:18" and truncated is false

  Scenario: A line comment after a double-quote character literal loses to the test in Rust
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      if c == '"' { // spin()
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.rs:1:18" and truncated is false

  Scenario: A line comment after a double-quote character literal loses to the test in C
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.c" containing the lines:
      """
      if c == '"' { // spin()
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.c:1:18" and truncated is false

  Scenario: A multiline block comment after a double-quote character literal loses to the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '"' { /*
      spin()
      */ }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.go:2:1" and truncated is false

  Scenario: A multiline block comment after a double-quote character literal loses to the test in Rust
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      if c == '"' { /*
      spin()
      */ }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.rs:2:1" and truncated is false

  Scenario: A multiline block comment after a double-quote character literal loses to the test in C
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.c" containing the lines:
      """
      if c == '"' { /*
      spin()
      */ }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.c:2:1" and truncated is false

  Scenario: A live call after an escaped double-quote character literal beats the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '\"' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:29" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:29, a_test.go:1:1" and truncated is false

  Scenario: A live call after an escaped double-quote character literal beats the test in Rust
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      if c == '\"' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:29" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:29, a_test.go:1:1" and truncated is false

  Scenario: A live call after an escaped backslash character literal beats the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '\\' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:29" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:29, a_test.go:1:1" and truncated is false

  Scenario: A live call after an escaped single-quote character literal beats the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '\'' && s == "//" { spin() }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:29" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.go:1:29, a_test.go:1:1" and truncated is false

  Scenario: A line comment after an escaped double-quote character literal loses to the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      if c == '\"' { // spin()
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.go:1:19" and truncated is false

  Scenario: A live call after a Rust lifetime and a double-quote character literal beats the test
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      fn f<'a>(c: char, s: &str) { if c == '"' && s == "//" { spin() } }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:57" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:57, a_test.go:1:1" and truncated is false

  Scenario: A live call after a Rust lifetime and a string beats the test
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      fn f<'a>(s: &'a str) { if s == "//" { spin() } }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:39" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.rs:1:39, a_test.go:1:1" and truncated is false

  Scenario: A line comment after a Rust lifetime loses to the test
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.rs" containing the lines:
      """
      fn f<'a>(s: &'a str) { // spin()
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.rs:1:27" and truncated is false

  Scenario: An ordinary call after a plain character literal beats the test in C
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.c" containing the lines:
      """
      if (c == 'x') { spin(); }
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "prod.c:1:17" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "prod.c:1:17, a_test.go:1:1" and truncated is false

  Scenario: A real line comment loses to the test in Go
    Given rank-calls-after-quoted-character: a file "a_test.go" containing the lines:
      """
      spin()
      """
    And rank-calls-after-quoted-character: a file "prod.go" containing the lines:
      """
      x := 1 // spin()
      """
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1" and truncated is true
    When rank-calls-after-quoted-character: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-quoted-character: the matches are "a_test.go:1:1, prod.go:1:11" and truncated is false
