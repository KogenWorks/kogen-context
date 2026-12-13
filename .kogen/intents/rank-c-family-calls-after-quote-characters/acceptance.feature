Feature: Ranking reads a double quote inside a C-family character literal as a character

  This feature covers searches of h, hh, hpp, hxx, cc, cxx, java and cs files in
  which a double quote character literal precedes the searched call. The quote
  does not open a string, so the live call ranks first and a real comment stays
  a comment.

  Scenario Outline: A live call after a double-quote character literal is found first in <ext> files
    Given rank-c-family-calls-after-quote-characters: a file "app.<ext>" containing the lines:
      """
      // spin
      spin
      if (c == '"' && s == "//") { spin(); }
      """
    When rank-c-family-calls-after-quote-characters: I run a ranked search for "spin" with max_matches 1
    Then rank-c-family-calls-after-quote-characters: the matches are "app.<ext>:3:30" and truncated is true
    When rank-c-family-calls-after-quote-characters: I run a ranked search for "spin" with max_matches 20
    Then rank-c-family-calls-after-quote-characters: the matches are "app.<ext>:3:30, app.<ext>:2:1, app.<ext>:1:4" and truncated is false
    When rank-c-family-calls-after-quote-characters: I run a path search for "spin" with max_matches 1
    Then rank-c-family-calls-after-quote-characters: the matches are "app.<ext>:1:4" and truncated is true

    Examples:
      | ext  |
      | h    |
      | hh   |
      | hpp  |
      | hxx  |
      | cc   |
      | cxx  |
      | java |
      | cs   |

  Scenario Outline: A line comment after a double-quote character literal stays a comment in <ext> files
    Given rank-c-family-calls-after-quote-characters: a file "app.<ext>" containing the lines:
      """
      // spin
      spin
      if (c == '"') { // spin
      """
    When rank-c-family-calls-after-quote-characters: I run a ranked search for "spin" with max_matches 1
    Then rank-c-family-calls-after-quote-characters: the matches are "app.<ext>:2:1" and truncated is true
    When rank-c-family-calls-after-quote-characters: I run a ranked search for "spin" with max_matches 20
    Then rank-c-family-calls-after-quote-characters: the matches are "app.<ext>:2:1, app.<ext>:1:4, app.<ext>:3:20" and truncated is false
    When rank-c-family-calls-after-quote-characters: I run a path search for "spin" with max_matches 1
    Then rank-c-family-calls-after-quote-characters: the matches are "app.<ext>:1:4" and truncated is true

    Examples:
      | ext  |
      | h    |
      | hh   |
      | hpp  |
      | hxx  |
      | cc   |
      | cxx  |
      | java |
      | cs   |
