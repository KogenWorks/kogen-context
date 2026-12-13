Feature: Ranking puts Elixir macro and guard definitions first

  This feature covers the ranked order of a search of Elixir files. A macro
  or guard definition introduced by defmacro, defmacrop, defguard or defguardp
  ranks as a definition, ahead of an earlier call, exactly as defp and
  defmodule already do. The default path order, other keywords and other
  extensions stay as they are.

  Scenario: defmacro in an ex file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defmacro spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:3:10" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:1:3" and truncated is true

  Scenario: defmacrop in an ex file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defmacrop spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:3:11" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:1:3" and truncated is true

  Scenario: defguard in an ex file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defguard spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:3:10" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:1:3" and truncated is true

  Scenario: defguardp in an ex file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defguardp spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:3:11" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:1:3" and truncated is true

  Scenario: defp in an ex file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defp spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:3:6" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:1:3" and truncated is true

  Scenario: defmodule in an ex file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defmodule spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:3:11" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:1:3" and truncated is true

  Scenario: defmacro in an exs file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      defmacro spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:3:10" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:1:3" and truncated is true

  Scenario: defmacrop in an exs file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      defmacrop spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:3:11" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:1:3" and truncated is true

  Scenario: defguard in an exs file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      defguard spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:3:10" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:1:3" and truncated is true

  Scenario: defguardp in an exs file outranks an earlier call and path order stays
    Given rank-elixir-macro-and-guard-definitions: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      defguardp spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:3:11" and truncated is true
    When rank-elixir-macro-and-guard-definitions: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:1:3" and truncated is true

  Scenario: A longer token before defmacro is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      notdefmacro spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:2:1" and truncated is true

  Scenario: A longer token before defguardp is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      notdefguardp spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.exs:2:1" and truncated is true

  Scenario: A longer token after defmacro is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defmacrox spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:2:1" and truncated is true

  Scenario: A longer name after defmacro is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defmacro spin_all(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.ex:2:1" and truncated is true

  Scenario: defmacro in a go file is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.go" containing the lines:
      """
      # spin
      spin(1)
      defmacro spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.go:2:1" and truncated is true

  Scenario: defmacrop in a py file is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.py" containing the lines:
      """
      # spin
      spin(1)
      defmacrop spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.py:2:1" and truncated is true

  Scenario: defguard in a rb file is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.rb" containing the lines:
      """
      # spin
      spin(1)
      defguard spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.rb:2:1" and truncated is true

  Scenario: defguardp in a js file is not a definition
    Given rank-elixir-macro-and-guard-definitions: a file "app.js" containing the lines:
      """
      # spin
      spin(1)
      defguardp spin(arg)
      """
    When rank-elixir-macro-and-guard-definitions: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-macro-and-guard-definitions: the matches are "app.js:2:1" and truncated is true
