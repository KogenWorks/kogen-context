Feature: Reject an empty check command list
  This feature runs the shell check script directly from the repository checkout.

  Scenario: No commands
    When context-check-sh-reject-no-args: I run "sh scripts/check.sh"
    Then context-check-sh-reject-no-args: the process has the following result and leaves no temporary directory
      | status | 2                                     |
      | stdout |                                       |
      | stderr | usage: scripts/check.sh COMMAND...\n  |

  Scenario: One passing command
    When context-check-sh-reject-no-args: I run "sh scripts/check.sh true"
    Then context-check-sh-reject-no-args: the process has the following result and leaves no temporary directory
      | status | 0                            |
      | stdout | check summary:\nPASS true\n  |
      | stderr |                              |

  Scenario: One passing and one failing command
    When context-check-sh-reject-no-args: I run "sh scripts/check.sh true 'echo boom; exit 1'"
    Then context-check-sh-reject-no-args: the process has the following result and leaves no temporary directory
      | status | 1                                                                                          |
      | stdout | == FAIL echo boom; exit 1\nboom\n\ncheck summary:\nPASS true\nFAIL echo boom; exit 1\n  |
      | stderr |                                                                                            |
