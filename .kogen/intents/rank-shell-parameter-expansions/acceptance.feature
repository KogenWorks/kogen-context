Feature: Ranking reads a shell hash inside a parameter expansion as text

  This feature covers ranked searches of shell files in which a hash appears
  in a parameter expansion or in a quoted string before the command, and the
  real comments that still rank below tests. The default path order and the
  Ruby handling stay as they are.

  Scenario: A source line with ${t#*/} before the command ranks above the test
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      v=${t#*/}; link_tool "$v"
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:12" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:12, tests/mac_env_test.sh:1:1" and truncated is false

  Scenario: A source line with ${t##*/} before the command ranks above the test
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      v=${t##*/}; link_tool "$v"
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:13" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:13, tests/mac_env_test.sh:1:1" and truncated is false

  Scenario: A source line with $# before the command ranks above the test
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      n=$#; link_tool "$n"
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:7" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:7, tests/mac_env_test.sh:1:1" and truncated is false

  Scenario: A source line with quoted hashes before the command ranks above the test
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      echo "#" " #"; link_tool "$v"
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:16" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:16, tests/mac_env_test.sh:1:1" and truncated is false

  Scenario: A whole-line shell comment ranks below the test
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      # link_tool
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "tests/mac_env_test.sh:1:1" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "tests/mac_env_test.sh:1:1, lib/mac-env.sh:1:3" and truncated is false

  Scenario: A trailing shell comment ranks below the test
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      echo hi # link_tool
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "tests/mac_env_test.sh:1:1" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "tests/mac_env_test.sh:1:1, lib/mac-env.sh:1:11" and truncated is false

  Scenario: A hash after a word in a Ruby file is still a comment
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.rb" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac_env.rb" containing the lines:
      """
      v = t#x; link_tool v
      """
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 1
    Then rank-shell-parameter-expansions: the matches are "tests/mac_env_test.rb:1:1" and truncated is true
    When rank-shell-parameter-expansions: I run a ranked search for "link_tool" with max_matches 20
    Then rank-shell-parameter-expansions: the matches are "tests/mac_env_test.rb:1:1, lib/mac_env.rb:1:10" and truncated is false

  Scenario: The default order stays path then line
    Given rank-shell-parameter-expansions: a file "tests/mac_env_test.sh" containing the lines:
      """
      link_tool foo
      """
    And rank-shell-parameter-expansions: a file "lib/mac-env.sh" containing the lines:
      """
      # link_tool
      """
    When rank-shell-parameter-expansions: I run a search for "link_tool" in the default order
    Then rank-shell-parameter-expansions: the matches are "lib/mac-env.sh:1:3, tests/mac_env_test.sh:1:1" and truncated is false
