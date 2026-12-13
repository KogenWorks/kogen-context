Feature: Ranked search puts live Go code above block comment examples

  This feature covers the ranked order of a search of Go files through the
  kogen-context request command, capped and uncapped.

  Scenario: The live definition wins the capped search
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      /* Removed code,
      func render() {},
      */
      func do() { render() }
      func render() {}
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 1
    Then context-rank-live-go-over-block-examples: the matches are "main.go:6" and truncated is true

  Scenario: The capped search of two keeps the call after the definition
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      /* Removed code,
      func render() {},
      */
      func do() { render() }
      func render() {}
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 2
    Then context-rank-live-go-over-block-examples: the matches are "main.go:6, main.go:5" and truncated is true

  Scenario: The commented example stays below the executable matches
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      /* Removed code,
      func render() {},
      */
      func do() { render() }
      func render() {}
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 100
    Then context-rank-live-go-over-block-examples: the matches are "main.go:6, main.go:5, main.go:3" and truncated is false
    And context-rank-live-go-over-block-examples: the packet keeps the version 1 search schema

  Scenario: A dereference assignment wins the capped search over a test reference
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      func do(out *int) {
      	*out = render()
      }
      """
    And context-rank-live-go-over-block-examples: a file "main_test.go" containing the lines:
      """
      package sample
      func TestDo() { render() }
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 1
    Then context-rank-live-go-over-block-examples: the matches are "main.go:3" and truncated is true

  Scenario: A dereference assignment outranks the test reference in the uncapped search
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      func do(out *int) {
      	*out = render()
      }
      """
    And context-rank-live-go-over-block-examples: a file "main_test.go" containing the lines:
      """
      package sample
      func TestDo() { render() }
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 100
    Then context-rank-live-go-over-block-examples: the matches are "main.go:3, main_test.go:2" and truncated is false

  Scenario: Real comments, quoted delimiters and path order are preserved when capped
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      var banner = "/* render"
      func render() {}
      /**
       * render notes
       */
      /* old:
      func render() {}
      */
      // render
       * render = the view
      """
    And context-rank-live-go-over-block-examples: a file "a.go" containing the lines:
      """
      func render() {}
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 4
    Then context-rank-live-go-over-block-examples: the matches are "a.go:1, main.go:3, main.go:2, main.go:5" and truncated is true

  Scenario: Real comments, quoted delimiters and path order are preserved when uncapped
    Given context-rank-live-go-over-block-examples: a file "main.go" containing the lines:
      """
      package sample
      var banner = "/* render"
      func render() {}
      /**
       * render notes
       */
      /* old:
      func render() {}
      */
      // render
       * render = the view
      """
    And context-rank-live-go-over-block-examples: a file "a.go" containing the lines:
      """
      func render() {}
      """
    When context-rank-live-go-over-block-examples: I run a ranked search for "render" with max_matches 100
    Then context-rank-live-go-over-block-examples: the matches are "a.go:1, main.go:3, main.go:2, main.go:5, main.go:8, main.go:10, main.go:11" and truncated is false
