Feature: Preserve Crane benchmark prerequisite diagnostics

  Scenario: Preserve the backslash in the reported missing binary
    Given context-crane-bench-preserve-diagnostic-escapes: a temporary caller with all benchmark tools on PATH
    When context-crane-bench-preserve-diagnostic-escapes: the caller runs sh scripts/crane-bench.sh 'missing\name'
    Then context-crane-bench-preserve-diagnostic-escapes: it exits 1 with exactly this line on stderr
      """
      crane-bench.sh: <cwd>/missing\name is not an executable file
      """

  Scenario Outline: Reject an invalid binary before the missing tool
    Given context-crane-bench-preserve-diagnostic-escapes: a temporary caller with every benchmark tool except "<tool>" on PATH
    And context-crane-bench-preserve-diagnostic-escapes: a non-executable file named "not-executable" in the caller directory
    When context-crane-bench-preserve-diagnostic-escapes: the caller runs sh scripts/crane-bench.sh '<binary>'
    Then context-crane-bench-preserve-diagnostic-escapes: it exits 1 with exactly this line on stderr
      """
      crane-bench.sh: <cwd>/<binary> is not an executable file
      """

    Examples:
      | tool    | binary         |
      | git     |                |
      | rg      |                |
      | tar     |                |
      | python3 |                |
      | git     | not-executable |
      | rg      | not-executable |
      | tar     | not-executable |
      | python3 | not-executable |

  Scenario Outline: Reject a missing tool with a valid binary without fetching Crane or writing outside TMPDIR
    Given context-crane-bench-preserve-diagnostic-escapes: a temporary caller with every benchmark tool except "<tool>" on PATH
    And context-crane-bench-preserve-diagnostic-escapes: an executable file named "context" in the caller directory
    When context-crane-bench-preserve-diagnostic-escapes: the caller runs sh scripts/crane-bench.sh 'context'
    Then context-crane-bench-preserve-diagnostic-escapes: it exits 1 with exactly this line on stderr
      """
      crane-bench.sh: <tool> is needed and was not found
      """
    And context-crane-bench-preserve-diagnostic-escapes: it neither fetches Crane nor writes outside its temporary directory

    Examples:
      | tool    |
      | git     |
      | rg      |
      | tar     |
      | python3 |
