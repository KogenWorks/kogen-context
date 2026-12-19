Feature: Reject unknown reftable block types
  This feature preserves reference lookup with valid section boundaries after
  the ref section.

  Scenario Outline: Keep reference lookup with a valid section boundary
    Given context-reftable-reject-unknown-block: a newer table with HEAD followed by "<boundary>" and an older table with "refs/heads/z"
    Then context-reftable-reject-unknown-block: lookup of "refs/heads/z" in the "newer table" reports "absent"
    And context-reftable-reject-unknown-block: lookup of "HEAD" in the "newer table" reports "id 2222222222222222222222222222222222222222"
    And context-reftable-reject-unknown-block: lookup of "refs/heads/z" in the "stack" reports "id 1111111111111111111111111111111111111111"

    Examples:
      | boundary |
      | footer   |
      | i        |
      | o        |
      | g        |
