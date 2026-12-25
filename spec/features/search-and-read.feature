Feature: Exact literal search, ranking, and bounded file reads

  Scenario: Exact case-sensitive search returns bytewise path order and skips non-UTF-8 and .git files
    Given a fresh checkout
    And the checkout has file "b/app.go" with content:
      """
      package main
      func main() { parse_config() }
      """
    And the checkout has file "a/lib.go" with content:
      """
      package lib
      func parse_config() {}
      func PARSE_CONFIG() {}
      """
    And the checkout has binary file "a/blob.bin" containing "parse_config"
    And the checkout has file ".git/hidden.txt" with content:
      """
      parse_config
      """
    When I send a search request for "parse_config" in order "path"
    Then the command exits with status 0
    And stderr is empty
    And the packet matches are exactly "a/lib.go:2,b/app.go:2"
    And the packet truncated flag is false
    And the checkout contents are unchanged

  Scenario: Search with no hits succeeds with an empty match list
    Given a fresh checkout
    And the checkout has file "src/main.rs" with content:
      """
      fn main() {}
      """
    When I send a search request for "missing_symbol" in order "path"
    Then the command exits with status 0
    And stderr is empty
    And the packet matches are exactly ""
    And the packet truncated flag is false

  Scenario: Search honors max_matches and max_line_chars limits and reports truncation
    Given a fresh checkout
    And the checkout has file "a.txt" with content:
      """
      hit_alpha_0123456789
      hit_beta_0123456789
      hit_gamma_0123456789
      """
    When I send a search request for "hit_" with max_matches 2 and max_line_chars 9
    Then the command exits with status 0
    And stderr is empty
    And the packet matches are exactly "a.txt:1,a.txt:2"
    And the first match text equals "hit_alpha"
    And the packet truncated flag is true
    And the packet reports search limits max_matches 2 and max_line_chars 9

  Scenario: Ranked search orders source definitions and calls before tests, generated code, comments, and docs
    Given a fresh checkout
    And the checkout has file "README.md" with content:
      """
      See parse_token for details.
      """
    And the checkout has file "src/a_comment.go" with content:
      """
      package p
      // parse_token comment
      """
    And the checkout has file "generated/gen.go" with content:
      """
      package gen
      var x = parse_token
      """
    And the checkout has file "src/parser_test.go" with content:
      """
      package p
      func TestIt() { parse_token() }
      """
    And the checkout has file "src/ref.go" with content:
      """
      package p
      var fnRef = parse_token
      """
    And the checkout has file "src/call.go" with content:
      """
      package p
      func run() { s := "http://example.com"; parse_token(s) }
      """
    And the checkout has file "src/def.go" with content:
      """
      package p
      func parse_token(s string) {}
      """
    When I send a search request for "parse_token" in order "ranked"
    Then the command exits with status 0
    And stderr is empty
    And the packet matches are exactly "src/def.go:2,src/call.go:2,src/ref.go:2,src/parser_test.go:2,generated/gen.go:2,src/a_comment.go:2,README.md:1"
    And the packet truncated flag is false

  Scenario: Ranked search still reports truncation when max_matches cuts ranked hits
    Given a fresh checkout
    And the checkout has file "README.md" with content:
      """
      run_job in docs
      """
    And the checkout has file "src/job.rs" with content:
      """
      fn run_job() {}
      fn caller() { run_job(); }
      """
    When I send a ranked search request for "run_job" with max_matches 1
    Then the command exits with status 0
    And stderr is empty
    And the packet matches are exactly "src/job.rs:1"
    And the packet truncated flag is true

  Scenario: Bounded read returns exact inclusive lines, total_lines, and clipped text
    Given a fresh checkout
    And the checkout has file "src/sample.txt" with content:
      """
      first line
      second_line_long
      third line
      fourth line
      """
    When I send a read request for "src/sample.txt" lines 2 to 3 with max_lines 5 and max_line_chars 11
    Then the command exits with status 0
    And stderr is empty
    And the read packet reports path "src/sample.txt" start 2 end 3 total_lines 4
    And the read packet lines are exactly "2:second_line,3:third line"
    And the packet reports read limits max_lines 5 and max_line_chars 11
    And the checkout contents are unchanged

  Scenario: Read refuses invalid ranges with invalid_range
    Given a fresh checkout
    And the checkout has file "src/short.txt" with content:
      """
      one
      two
      """
    When I send a read request for "src/short.txt" lines 2 to 1 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And stderr is empty
    And the packet error code is "invalid_range"
    When I send a read request for "src/short.txt" lines 1 to 2 with max_lines 1 and max_line_chars 50
    Then the command exits with status 1
    And stderr is empty
    And the packet error code is "invalid_range"
    When I send a read request for "src/short.txt" lines 1 to 5 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And stderr is empty
    And the packet error code is "invalid_range"

  Scenario: Read refuses lexical and symlink path escapes
    Given a fresh checkout
    And an outside file "secret.txt" with content "top secret"
    And the checkout has a symlink "escape.txt" pointing to outside file "secret.txt"
    When I send a read request for "../secret.txt" lines 1 to 1 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And stderr is empty
    And the packet error code is "path_outside_root"
    When I send a read request for "escape.txt" lines 1 to 1 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And stderr is empty
    And the packet error code is "path_outside_root"

  Scenario: Read refuses missing files, directories, non-UTF-8 files, and missing roots
    Given a fresh checkout
    And the checkout has file "dir/inside.txt" with content:
      """
      hello
      """
    And the checkout has binary file "raw.bin" containing "hello"
    When I send a read request for "missing.txt" lines 1 to 1 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And the packet error code is "not_found"
    When I send a read request for "dir" lines 1 to 1 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And the packet error code is "not_a_file"
    When I send a read request for "raw.bin" lines 1 to 1 with max_lines 10 and max_line_chars 50
    Then the command exits with status 1
    And the packet error code is "not_text"
    When I send a search request for "hello" against a missing root
    Then the command exits with status 1
    And the packet error code is "root_not_directory"

  Scenario: Unversioned search and read match path-ordered search and bounded read
    Given a fresh checkout
    And the checkout has file "main.py" with content:
      """
      def greet():
          return "hi"
      """
    When I run unversioned search on the checkout for "greet"
    Then the command exits with status 0
    And stderr is empty
    And stdout contains '"path":"main.py","line":1,"column":5'
    When I run unversioned read on the checkout for "main.py" lines 1 to 2
    Then the command exits with status 0
    And stderr is empty
    And stdout contains '"total_lines":2'
    And stdout contains '"line":2,"text":"    return \"hi\""'
