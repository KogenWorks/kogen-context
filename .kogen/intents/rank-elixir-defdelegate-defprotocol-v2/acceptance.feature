Feature: Ranking puts Elixir defdelegate and defprotocol definitions first

  This feature covers the ranked order of a search of Elixir files. A line
  introduced by defdelegate or defprotocol ranks as a definition, ahead of an
  earlier call, exactly as defp and defmodule already do. The default path
  order, other keywords and other extensions stay as they are.

  Scenario: defdelegate in an ex file outranks an earlier call and path order stays
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defdelegate spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:3:13" and truncated is true
    When rank-elixir-defdelegate-defprotocol-v2: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:1:3" and truncated is true

  Scenario: defdelegate in an exs file outranks an earlier call and path order stays
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      defdelegate spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.exs:3:13" and truncated is true
    When rank-elixir-defdelegate-defprotocol-v2: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.exs:1:3" and truncated is true

  Scenario: defprotocol in an ex file outranks an earlier call and path order stays
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defprotocol spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:3:13" and truncated is true
    When rank-elixir-defdelegate-defprotocol-v2: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:1:3" and truncated is true

  Scenario: defprotocol in an exs file outranks an earlier call and path order stays
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.exs" containing the lines:
      """
      # spin
      spin(1)
      defprotocol spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.exs:3:13" and truncated is true
    When rank-elixir-defdelegate-defprotocol-v2: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.exs:1:3" and truncated is true

  Scenario: defp in an ex file outranks an earlier call and path order stays
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defp spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:3:6" and truncated is true
    When rank-elixir-defdelegate-defprotocol-v2: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:1:3" and truncated is true

  Scenario: A longer token after defdelegate is not a definition
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defdelegatex spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:2:1" and truncated is true

  Scenario: A longer name after defprotocol is not a definition
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.ex" containing the lines:
      """
      # spin
      spin(1)
      defprotocol spin_all(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.ex:2:1" and truncated is true

  Scenario: defprotocol in a go file is not a definition
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.go" containing the lines:
      """
      # spin
      spin(1)
      defprotocol spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.go:2:1" and truncated is true

  Scenario: defdelegate in a py file is not a definition
    Given rank-elixir-defdelegate-defprotocol-v2: a file "app.py" containing the lines:
      """
      # spin
      spin(1)
      defdelegate spin(arg)
      """
    When rank-elixir-defdelegate-defprotocol-v2: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-defdelegate-defprotocol-v2: the matches are "app.py:2:1" and truncated is true
