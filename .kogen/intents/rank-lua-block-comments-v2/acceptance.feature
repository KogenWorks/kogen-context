Feature: Ranking treats Lua block comments as comments

  This feature covers the ranked order of a search of Lua files. Lines inside
  a basic multi-line block comment ranked as live code before; they are now
  comments and rank after a test call. The default path order stays as it is.

  Scenario: A match inside a Lua block comment ranks after a test call and path order stays
    Given rank-lua-block-comments-v2: a file "a.lua" containing the lines:
      """
      --[[
        target_fn()
      ]]
      """
    Given rank-lua-block-comments-v2: a file "z_test.lua" containing the lines:
      """
      target_fn()
      """
    When rank-lua-block-comments-v2: I run a ranked search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "z_test.lua:1:1" and truncated is true
    When rank-lua-block-comments-v2: I run a path-order search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.lua:2:3" and truncated is true

  Scenario: A match on the opening line of a Lua block comment ranks after a test call
    Given rank-lua-block-comments-v2: a file "a.lua" containing the lines:
      """
      --[[ target_fn()
      ]]
      """
    Given rank-lua-block-comments-v2: a file "z_test.lua" containing the lines:
      """
      target_fn()
      """
    When rank-lua-block-comments-v2: I run a ranked search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "z_test.lua:1:1" and truncated is true
    When rank-lua-block-comments-v2: I run a path-order search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.lua:1:6" and truncated is true

  Scenario: A call after the Lua block comment closes still outranks a test call
    Given rank-lua-block-comments-v2: a file "a.lua" containing the lines:
      """
      --[[
      target_fn()
      ]]
      target_fn()
      """
    Given rank-lua-block-comments-v2: a file "z_test.lua" containing the lines:
      """
      target_fn()
      """
    When rank-lua-block-comments-v2: I run a ranked search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.lua:4:1" and truncated is true
    When rank-lua-block-comments-v2: I run a path-order search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.lua:2:1" and truncated is true

  Scenario: A block comment opener inside a Lua string does not start a comment
    Given rank-lua-block-comments-v2: a file "a.lua" containing the lines:
      """
      s = "--[["
      target_fn()
      """
    Given rank-lua-block-comments-v2: a file "z_test.lua" containing the lines:
      """
      target_fn()
      """
    When rank-lua-block-comments-v2: I run a ranked search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.lua:2:1" and truncated is true
    When rank-lua-block-comments-v2: I run a path-order search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.lua:2:1" and truncated is true

  Scenario: The block comment opener means nothing in an sql file
    Given rank-lua-block-comments-v2: a file "a.sql" containing the lines:
      """
      --[[
      target_fn()
      ]]
      """
    Given rank-lua-block-comments-v2: a file "z_test.sql" containing the lines:
      """
      target_fn()
      """
    When rank-lua-block-comments-v2: I run a ranked search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.sql:2:1" and truncated is true
    When rank-lua-block-comments-v2: I run a path-order search for "target_fn" with max_matches 1
    Then rank-lua-block-comments-v2: the matches are "a.sql:2:1" and truncated is true
