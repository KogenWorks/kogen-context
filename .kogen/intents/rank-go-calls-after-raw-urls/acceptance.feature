Feature: Ranking treats a Go raw string as a string

  This feature covers the ranked order of a search of Go files. A comment
  marker inside a backtick raw string, such as the slashes of a URL, does not
  make the line a comment, so a call after the raw string ranks like a call
  after a quoted string. Real line and block comments after the raw string stay
  comments.

  Scenario: A call after a raw string URL outranks a test reference when truncated
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f(`https://example.com`); target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 1
    Then rank-go-calls-after-raw-urls: the matches are "client.go:1:27" and truncated is true

  Scenario: A call after a raw string URL outranks a test reference without truncation
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f(`https://example.com`); target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "client.go:1:27, a_test.go:1:1" and truncated is false

  Scenario: A call after a quoted URL ranks the same way
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f("https://example.com"); target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 1
    Then rank-go-calls-after-raw-urls: the matches are "client.go:1:27" and truncated is true

  Scenario: A line comment after a raw string is still a comment
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f(`https://example.com`) // target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "a_test.go:1:1, client.go:1:29" and truncated is false

  Scenario: A block comment after a raw string is still a comment
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f(`https://example.com`) /* target()
      target() */
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "a_test.go:1:1, client.go:1:29, client.go:2:1" and truncated is false

  Scenario: A raw string spanning lines keeps its text a string and ends at its closing backtick
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      const s = `
      // target is text
      https://example.com`; target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "client.go:3:23, client.go:2:4, a_test.go:1:1" and truncated is false

  Scenario: A comment after the end of a raw string spanning lines is still a comment
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      const s = `
      https://example.com`; /* target() */
      const t = `
      a`; // target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "a_test.go:1:1, client.go:2:26, client.go:4:8" and truncated is false

  Scenario: A backslash does not escape the closing backtick of a raw string
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f(`C:\`) // target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "a_test.go:1:1, client.go:1:13" and truncated is false

  Scenario: A backtick rune literal does not open a raw string
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      r := '`'
      x := 1 // target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "a_test.go:1:1, client.go:2:11" and truncated is false

  Scenario: A backtick in a Rust file opens no raw string
    Given rank-go-calls-after-raw-urls: a file "a_test.rs" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.rs" containing the lines:
      """
      let a = `; // target()
      """
    When rank-go-calls-after-raw-urls: I run a ranked search for "target" with max_matches 20
    Then rank-go-calls-after-raw-urls: the matches are "a_test.rs:1:1, client.rs:1:15" and truncated is false

  Scenario: The default path order is unchanged
    Given rank-go-calls-after-raw-urls: a file "a_test.go" containing the lines:
      """
      target()
      """
    And rank-go-calls-after-raw-urls: a file "client.go" containing the lines:
      """
      f(`https://example.com`); target()
      """
    When rank-go-calls-after-raw-urls: I run a search for "target" in the default order
    Then rank-go-calls-after-raw-urls: the matches are "a_test.go:1:1, client.go:1:27" and truncated is false
