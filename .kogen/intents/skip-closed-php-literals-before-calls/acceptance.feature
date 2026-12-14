Feature: Ranking skips closed single-quoted strings in PHP files

  This feature covers ranked and path-order searches of .php files in which a
  closed single-quoted string holding // or # precedes the searched call. The
  marker is part of the string, so the call ranks as a call, while a real
  comment after the string, an unclosed single quote, double-quoted strings and
  other languages keep their present reading.

  Scenario Outline: A call after a closed single-quoted string ranks as a call
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      // spin
      spin
      <line>
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 1
    Then skip-closed-php-literals-before-calls: the matches are "a.php:3" and truncated is true
    When skip-closed-php-literals-before-calls: I run a path-order search for "spin" with max_matches 1
    Then skip-closed-php-literals-before-calls: the matches are "a.php:1" and truncated is true

    Examples:
      | line |
      | $url = 'https://example.test'; spin($url); |
      | $tag = '#top'; spin($tag); |
      | $a = 'x'; $b = '#'; spin($b); |
      | $a = 'a' . 'b // c'; spin($a); |

  Scenario: A call after an escaped quote in a single-quoted string ranks as a call
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      // spin
      spin
      $s = 'it\'s // x'; spin($s);
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 1
    Then skip-closed-php-literals-before-calls: the matches are "a.php:3" and truncated is true
    When skip-closed-php-literals-before-calls: I run a path-order search for "spin" with max_matches 1
    Then skip-closed-php-literals-before-calls: the matches are "a.php:1" and truncated is true

  Scenario: A call after an escaped backslash in a single-quoted string ranks as a call
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      // spin
      spin
      $a = '\\'; $b = '//'; spin($b);
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 1
    Then skip-closed-php-literals-before-calls: the matches are "a.php:3" and truncated is true
    When skip-closed-php-literals-before-calls: I run a path-order search for "spin" with max_matches 1
    Then skip-closed-php-literals-before-calls: the matches are "a.php:1" and truncated is true

  Scenario Outline: A real comment after a closed single-quoted string stays a comment
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      <line>
      $b = spin;
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 3
    Then skip-closed-php-literals-before-calls: the matches are "a.php:2, a.php:1" and truncated is false
    When skip-closed-php-literals-before-calls: I run a path-order search for "spin" with max_matches 3
    Then skip-closed-php-literals-before-calls: the matches are "a.php:1, a.php:2" and truncated is false

    Examples:
      | line |
      | $a = 'x'; // spin |
      | $a = 'x'; # spin |
      | $a = 'x' . 'y'; # spin |

  Scenario Outline: An unclosed single quote keeps the rest of the line a comment
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      <line>
      $y = spin;
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 3
    Then skip-closed-php-literals-before-calls: the matches are "a.php:2, a.php:1" and truncated is false

    Examples:
      | line |
      | $x = ' # spin |
      | $x = ' // spin |

  Scenario: An unclosed single quote that ends in an escaped quote keeps the rest of the line a comment
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      $x = 'it\' # spin
      $y = spin;
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 3
    Then skip-closed-php-literals-before-calls: the matches are "a.php:2, a.php:1" and truncated is false

  Scenario: A double-quoted string holding a hash still hides no call and no comment
    Given skip-closed-php-literals-before-calls: a file "a.php" containing the lines:
      """
      // spin
      $x = "# " . spin;
      # spin
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 3
    Then skip-closed-php-literals-before-calls: the matches are "a.php:2, a.php:1, a.php:3" and truncated is false

  Scenario Outline: Other languages keep reading comment markers after single quotes
    Given skip-closed-php-literals-before-calls: a file "<file>" containing the lines:
      """
      <line>
      spin;
      """
    When skip-closed-php-literals-before-calls: I run a ranked search for "spin" with max_matches 3
    Then skip-closed-php-literals-before-calls: the matches are "<file>:2, <file>:1" and truncated is false

    Examples:
      | file | line |
      | a.swift | let u = '//x'; spin(u) |
      | a.lua | u = '--x'; spin(u) |
