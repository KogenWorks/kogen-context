Feature: Ranking puts Elixir defp and defmodule first

  This feature covers the ranked order of a search of Elixir files. A private
  function definition introduced by defp and a module declaration introduced by
  defmodule rank as definitions, ahead of calls and references in earlier
  paths. Other keywords, other languages, comments and the default path order
  stay as they are.

  Scenario: A private function definition outranks an earlier call when truncated
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      dispatch(scope, req, now)
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      defp dispatch(scope, req, now) do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "b.ex:1:6" and truncated is true

  Scenario: A private function definition is listed before an earlier call without truncation
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      dispatch(scope, req, now)
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      defp dispatch(scope, req, now) do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 20
    Then rank-elixir-defp-and-defmodule: the matches are "b.ex:1:6, a.ex:1:1" and truncated is false

  Scenario: A module declaration outranks an earlier alias reference when truncated
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      alias Studio.Loop.Queue
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      defmodule Studio.Loop do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "Studio.Loop" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "b.ex:1:11" and truncated is true

  Scenario: A module declaration is listed before an earlier alias reference without truncation
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      alias Studio.Loop.Queue
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      defmodule Studio.Loop do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "Studio.Loop" with max_matches 20
    Then rank-elixir-defp-and-defmodule: the matches are "b.ex:1:11, a.ex:1:7" and truncated is false

  Scenario: A private function definition in an exs script outranks an earlier call
    Given rank-elixir-defp-and-defmodule: a file "a.exs" containing the lines:
      """
      dispatch(scope, req, now)
      """
    And rank-elixir-defp-and-defmodule: a file "b.exs" containing the lines:
      """
      defp dispatch(scope, req, now) do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "b.exs:1:6" and truncated is true

  Scenario: A public function definition still outranks an earlier call
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      dispatch(scope, req, now)
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      def dispatch(scope, req, now) do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "b.ex:1:5" and truncated is true

  Scenario: A commented private function definition stays below a call
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      # defp dispatch(scope, req, now) do
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      dispatch(scope, req, now)
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 20
    Then rank-elixir-defp-and-defmodule: the matches are "b.ex:1:1, a.ex:1:8" and truncated is false

  Scenario: A longer name after a private function keyword is not a definition
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      dispatch(scope)
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      defp dispatch_all(scope) do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "a.ex:1:1" and truncated is true

  Scenario: A private function keyword in a Go file is not a definition
    Given rank-elixir-defp-and-defmodule: a file "a.go" containing the lines:
      """
      dispatch(scope, req, now)
      """
    And rank-elixir-defp-and-defmodule: a file "b.go" containing the lines:
      """
      defp dispatch(scope, req, now) do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "dispatch" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "a.go:1:1" and truncated is true

  Scenario: A module keyword in a Python file is not a definition
    Given rank-elixir-defp-and-defmodule: a file "a.py" containing the lines:
      """
      alias Studio.Loop.Queue
      """
    And rank-elixir-defp-and-defmodule: a file "b.py" containing the lines:
      """
      defmodule Studio.Loop do
      """
    When rank-elixir-defp-and-defmodule: I run a ranked search for "Studio.Loop" with max_matches 1
    Then rank-elixir-defp-and-defmodule: the matches are "a.py:1:7" and truncated is true

  Scenario: The default path order is unchanged
    Given rank-elixir-defp-and-defmodule: a file "a.ex" containing the lines:
      """
      dispatch(scope, req, now)
      """
    And rank-elixir-defp-and-defmodule: a file "b.ex" containing the lines:
      """
      defp dispatch(scope, req, now) do
      """
    When rank-elixir-defp-and-defmodule: I run a search for "dispatch" in the default order
    Then rank-elixir-defp-and-defmodule: the matches are "a.ex:1:1, b.ex:1:6" and truncated is false
