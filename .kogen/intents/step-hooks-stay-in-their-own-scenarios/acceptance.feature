Feature: A cleanup hook acts only on the scenarios of its own Intent
  This feature runs the project's acceptance command on earlier Intents, with every step file loaded and TMPDIR set to a new empty folder.

  Scenario: Earlier Intents pass together and the changed checkouts are removed
    When step-hooks-stay-in-their-own-scenarios: the acceptance command runs on the features of these Intents
      | intent                                    |
      | cli-refuses-arguments-that-are-not-utf-8  |
      | context-help-lists-every-command          |
      | search-reports-directory-traversal-errors |
    Then step-hooks-stay-in-their-own-scenarios: the run ends with exit 0 and the summary "11 scenarios (11 passed)"
    And step-hooks-stay-in-their-own-scenarios: the temporary folder holds no entry whose name starts with "kogen-search-"

  Scenario: No bounded-read scenario fails in the hook of another Intent
    When step-hooks-stay-in-their-own-scenarios: the acceptance command runs on the features of these Intents
      | intent                                 |
      | k-context-literal-search-bounded-reads |
    Then step-hooks-stay-in-their-own-scenarios: the run executes 32 scenarios and none fails with the message "this.restore is not iterable"
