Feature: Ranking reads Elixir character literals and sigils before a # comment marker

  This feature covers ranked and path-order searches of .ex and .exs files in
  which a ? character literal or a closed single-line sigil holding a #
  precedes the searched call. The # is part of the literal, so the call ranks
  as a call, while a real # comment after the literal still ranks as a comment
  and other languages with # comments keep their present reading.

  Scenario Outline: A call after a ? literal or sigil holding a # ranks as a call in <file>
    Given rank-elixir-calls-after-char-and-sigils: a file "<file>" containing the lines:
      """
      # spin
      spin
      <line>
      """
    When rank-elixir-calls-after-char-and-sigils: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-calls-after-char-and-sigils: the matches are "<file>:3" and truncated is true
    When rank-elixir-calls-after-char-and-sigils: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-calls-after-char-and-sigils: the matches are "<file>:1" and truncated is true

    Examples:
      | file | line |
      | a.ex | if ch == ?#, do: spin(rest) |
      | a.ex | if Regex.match?(~r/#/, s), do: spin(s) |
      | a.ex | if Regex.match?(~s(#), s), do: spin(s) |
      | a.ex | if ch == ?" and s == "#", do: spin(s) |
      | a.ex | if ch == ?' and s == '#', do: spin(s) |
      | a.ex | if ch == ?\\#, do: spin(rest) |
      | a.ex | if ch == ?\\" and s == "#", do: spin(s) |
      | a.ex | x = ~c[#]; spin(s) |
      | a.ex | x = ~w{#}; spin(s) |
      | a.ex | x = ~s<#>; spin(s) |
      | a.ex | x = ~r\|#\|; spin(s) |
      | a.ex | x = ~s"#"; spin(s) |
      | a.ex | x = ~s'#'; spin(s) |
      | a.ex | x = ~r/\\/#/; spin(s) |
      | a.exs | if ch == ?#, do: spin(rest) |
      | a.exs | if Regex.match?(~r/#/, s), do: spin(s) |
      | a.exs | if Regex.match?(~s(#), s), do: spin(s) |
      | a.exs | if ch == ?" and s == "#", do: spin(s) |
      | a.exs | if ch == ?' and s == '#', do: spin(s) |
      | a.exs | if ch == ?\\#, do: spin(rest) |
      | a.exs | if ch == ?\\" and s == "#", do: spin(s) |
      | a.exs | x = ~c[#]; spin(s) |
      | a.exs | x = ~w{#}; spin(s) |
      | a.exs | x = ~s<#>; spin(s) |
      | a.exs | x = ~r\|#\|; spin(s) |
      | a.exs | x = ~s"#"; spin(s) |
      | a.exs | x = ~s'#'; spin(s) |
      | a.exs | x = ~r/\\/#/; spin(s) |

  Scenario Outline: A real # comment after a ? literal or sigil stays a comment in <file>
    Given rank-elixir-calls-after-char-and-sigils: a file "<file>" containing the lines:
      """
      # spin
      spin
      <line>
      """
    When rank-elixir-calls-after-char-and-sigils: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-calls-after-char-and-sigils: the matches are "<file>:2" and truncated is true
    When rank-elixir-calls-after-char-and-sigils: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-calls-after-char-and-sigils: the matches are "<file>:1" and truncated is true

    Examples:
      | file | line |
      | a.ex | # spin(s) |
      | a.ex | if ch == ?#, do: run(rest) # spin(rest) |
      | a.ex | x = ~r/#/ # spin(s) |
      | a.ex | x = ~s(#) # spin(s) |
      | a.ex | x = ~s"#" # spin(s) |
      | a.ex | if ch == ?" # spin(s) |
      | a.ex | if ch == ?' # spin(s) |
      | a.ex | x = ?\\# # spin(s) |
      | a.exs | # spin(s) |
      | a.exs | if ch == ?#, do: run(rest) # spin(rest) |
      | a.exs | x = ~r/#/ # spin(s) |
      | a.exs | x = ~s(#) # spin(s) |
      | a.exs | x = ~s"#" # spin(s) |
      | a.exs | if ch == ?" # spin(s) |
      | a.exs | if ch == ?' # spin(s) |
      | a.exs | x = ?\\# # spin(s) |

  Scenario Outline: Other languages with # comments keep reading # after ? and ~ as a comment in <file>
    Given rank-elixir-calls-after-char-and-sigils: a file "<file>" containing the lines:
      """
      # spin
      spin
      <line>
      """
    When rank-elixir-calls-after-char-and-sigils: I run a ranked search for "spin" with max_matches 1
    Then rank-elixir-calls-after-char-and-sigils: the matches are "<file>:2" and truncated is true
    When rank-elixir-calls-after-char-and-sigils: I run a path-order search for "spin" with max_matches 1
    Then rank-elixir-calls-after-char-and-sigils: the matches are "<file>:1" and truncated is true

    Examples:
      | file | line |
      | a.rb | if ch == ?#, do: spin(rest) |
      | a.rb | x = ~r/#/; spin(s) |
      | a.pl | if ch == ?#, do: spin(rest) |
      | a.pl | x = ~r/#/; spin(s) |
