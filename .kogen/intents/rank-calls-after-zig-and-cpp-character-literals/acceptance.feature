Feature: Ranking reads a double quote inside a Zig or C++ character literal as a character

  This feature covers ranked searches of Zig and C++ files in which a double
  quote character literal precedes the searched call. The quote does not open a
  string, so a live call ranks above a test reference and a comment ranks below
  it.

  Scenario: A live call after a double-quote character literal beats the test in Zig
    Given rank-calls-after-zig-and-cpp-character-literals: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-calls-after-zig-and-cpp-character-literals: a file "a.zig" containing the lines:
      """
      if (c == '"' and mem.eql(u8, s, "//")) { spin(); }
      """
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a.zig:1:42" and truncated is true
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a.zig:1:42, a_test.go:2:16" and truncated is false

  Scenario: A live call after a double-quote character literal beats the test in C++
    Given rank-calls-after-zig-and-cpp-character-literals: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-calls-after-zig-and-cpp-character-literals: a file "a.cpp" containing the lines:
      """
      if (c == '"' && s == "//") { spin(); }
      """
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a.cpp:1:30" and truncated is true
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a.cpp:1:30, a_test.go:2:16" and truncated is false

  Scenario: A line comment after a double-quote character literal loses to the test in Zig
    Given rank-calls-after-zig-and-cpp-character-literals: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-calls-after-zig-and-cpp-character-literals: a file "a.zig" containing the lines:
      """
      if (c == '"') { // spin();
      """
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a_test.go:2:16" and truncated is true
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a_test.go:2:16, a.zig:1:20" and truncated is false

  Scenario: A line comment after a double-quote character literal loses to the test in C++
    Given rank-calls-after-zig-and-cpp-character-literals: a file "a_test.go" containing the lines:
      """
      package a
      func TestA() { spin() }
      """
    And rank-calls-after-zig-and-cpp-character-literals: a file "a.cpp" containing the lines:
      """
      if (c == '"') { // spin();
      """
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 1
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a_test.go:2:16" and truncated is true
    When rank-calls-after-zig-and-cpp-character-literals: I run a ranked search for "spin" with max_matches 20
    Then rank-calls-after-zig-and-cpp-character-literals: the matches are "a_test.go:2:16, a.cpp:1:20" and truncated is false
