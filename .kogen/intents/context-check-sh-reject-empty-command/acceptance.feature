Feature: Reject empty check command arguments

  Scenario: An empty command argument is a usage error
    When context-check-sh-reject-empty-command: I run "sh scripts/check.sh ''" in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 2                                   |
      | stdout |                                     |
      | stderr | usage: scripts/check.sh COMMAND...\n |

  Scenario: A leading spaces-only command is a usage error
    When context-check-sh-reject-empty-command: I run "sh scripts/check.sh '   ' true" in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 2                                   |
      | stdout |                                     |
      | stderr | usage: scripts/check.sh COMMAND...\n |

  Scenario: A trailing spaces-only command is a usage error
    When context-check-sh-reject-empty-command: I run "sh scripts/check.sh true '   '" in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 2                                   |
      | stdout |                                     |
      | stderr | usage: scripts/check.sh COMMAND...\n |

  Scenario: A trailing empty command prevents earlier commands from running
    When context-check-sh-reject-empty-command: I run 'sh scripts/check.sh "touch ran" ""' in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 2                                   |
      | stdout |                                     |
      | stderr | usage: scripts/check.sh COMMAND...\n |
      | ran    | absent                              |

  Scenario: Existing no-argument, passing and mixed results stay unchanged
    When context-check-sh-reject-empty-command: I run "sh scripts/check.sh" in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 2                                   |
      | stdout |                                     |
      | stderr | usage: scripts/check.sh COMMAND...\n |
    When context-check-sh-reject-empty-command: I run "sh scripts/check.sh true" in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 0                          |
      | stdout | check summary:\nPASS true\n |
      | stderr |                            |
    When context-check-sh-reject-empty-command: I run "sh scripts/check.sh true 'echo boom; exit 1'" in an empty directory
    Then context-check-sh-reject-empty-command: the invocation has this exact result
      | status | 1                                                                                    |
      | stdout | == FAIL echo boom; exit 1\nboom\n\ncheck summary:\nPASS true\nFAIL echo boom; exit 1\n |
      | stderr |                                                                                      |
