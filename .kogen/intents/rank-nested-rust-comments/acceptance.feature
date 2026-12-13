Feature: Ranking nests Rust block comments

  This feature covers ranked searches of Rust files in which a call sits inside
  or after nested block comments. Rust block comments nest, so a call before the
  outermost close is a comment and ranks below a test, and a call after it is
  live. Go and C block comments end at the first close.

  Scenario: A call inside a nested block comment on one line loses to the test
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { /* outer /* inner */ spin(); */ }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16, a.rs:1:36" and truncated is false

  Scenario: A call after an inner close on distinct lines loses to the test
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() {
          /* outer
          /* inner
          */
          spin();
          */
      }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16, a.rs:5:5" and truncated is false

  Scenario: A call after two closes of a three-level comment loses to the test
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() {
          /* one /* two /* three */ */ spin(); */
      }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16, a.rs:2:34" and truncated is false

  Scenario: A call after the outer close of a nested comment stays live
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { /* outer /* inner */ */ spin(); }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.rs:1:39" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.rs:1:39, a_test.go:2:16" and truncated is false

  Scenario: A call after the outer close on its own line stays live
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() {
          /* outer
          /* inner */
          */ spin();
      }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.rs:4:8" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.rs:4:8, a_test.go:2:16" and truncated is false

  Scenario: A call after the outer close of a three-level comment stays live
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { /* one /* two /* three */ */ */ spin(); }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.rs:1:47" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.rs:1:47, a_test.go:2:16" and truncated is false

  Scenario: A Go block comment still ends at the first close
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.go" containing the lines:
      """
      fn caller() { /* outer /* inner */ spin(); */ }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.go:1:36" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.go:1:36, a_test.go:2:16" and truncated is false

  Scenario: A C block comment still ends at the first close
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.c" containing the lines:
      """
      fn caller() { /* outer /* inner */ spin(); */ }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.c:1:36" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.c:1:36, a_test.go:2:16" and truncated is false

  Scenario: An ordinary Rust block comment still loses to the test
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { /* spin(); */ }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16, a.rs:1:18" and truncated is false

  Scenario: A Rust line comment still loses to the test
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { // spin();
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a_test.go:2:16, a.rs:1:18" and truncated is false

  Scenario: A Rust raw string with a comment opener keeps the call live
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { let s = r#"/*"#; spin(); }
      """
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.rs:1:32" and truncated is true
    When rank-nested-rust-comments: I run a ranked search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.rs:1:32, a_test.go:2:16" and truncated is false

  Scenario: Path order is unchanged for the nested comment fixture
    Given rank-nested-rust-comments: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-nested-rust-comments: a file "a.rs" containing the lines:
      """
      fn caller() { /* outer /* inner */ spin(); */ }
      """
    When rank-nested-rust-comments: I run a default-order search for "spin" with max_matches 1
    Then rank-nested-rust-comments: the matches are "a.rs:1:36" and truncated is true
    When rank-nested-rust-comments: I run a default-order search for "spin" with max_matches 20
    Then rank-nested-rust-comments: the matches are "a.rs:1:36, a_test.go:2:16" and truncated is false
