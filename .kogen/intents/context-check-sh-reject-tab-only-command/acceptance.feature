Feature: Reject blank check command arguments before execution
  These scenarios invoke sh scripts/check.sh with one command per argument.
  The tab case passes the same arguments as sh scripts/check.sh 'true' "$(printf '\t')".
  The newline case passes a literal newline as one argument.

  Scenario: A tab-only command is rejected
    When context-check-sh-reject-tab-only-command: I run the check script with "true" then tab as arguments
    Then context-check-sh-reject-tab-only-command: the invocation has this exact result
      | status | 2                                     |
      | stdout |                                       |
      | stderr | usage: scripts/check.sh COMMAND...\n |
      | marker | absent                                |

  Scenario: A newline-only command is rejected
    When context-check-sh-reject-tab-only-command: I run the check script with "true" then newline as arguments
    Then context-check-sh-reject-tab-only-command: the invocation has this exact result
      | status | 2                                     |
      | stdout |                                       |
      | stderr | usage: scripts/check.sh COMMAND...\n |
      | marker | absent                                |

  Scenario: A command of mixed spaces and tabs is rejected
    When context-check-sh-reject-tab-only-command: I run the check script with "true" then spaces-and-tabs as arguments
    Then context-check-sh-reject-tab-only-command: the invocation has this exact result
      | status | 2                                     |
      | stdout |                                       |
      | stderr | usage: scripts/check.sh COMMAND...\n |
      | marker | absent                                |

  Scenario: Rejection prevents earlier commands from running
    When context-check-sh-reject-tab-only-command: I run the check script with ": > ran" then tab as arguments
    Then context-check-sh-reject-tab-only-command: the invocation has this exact result
      | status | 2                                     |
      | stdout |                                       |
      | stderr | usage: scripts/check.sh COMMAND...\n |
      | marker | absent                                |

  Scenario: A passing command keeps its report
    When context-check-sh-reject-tab-only-command: I run the check script with "true" as its only argument
    Then context-check-sh-reject-tab-only-command: the invocation has this exact result
      | status | 0                            |
      | stdout | check summary:\nPASS true\n |
      | stderr |                              |
      | marker | absent                       |

  Scenario: A failing command keeps its report
    When context-check-sh-reject-tab-only-command: I run the check script with "false" as its only argument
    Then context-check-sh-reject-tab-only-command: the invocation has this exact result
      | status | 1                                                 |
      | stdout | == FAIL false\n\ncheck summary:\nFAIL false\n     |
      | stderr |                                                   |
      | marker | absent                                            |
