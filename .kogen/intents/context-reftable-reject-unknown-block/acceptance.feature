Feature: Reject unknown reftable block types
  This feature replays the reported corrupt block type X from
  cargo test --quiet repro_corrupt_block_type_not_rejected, which reported
  `expected None for corrupt block type X, got Some(is_some=false)`.

  Scenario: Reject an unknown block after the ref section
    Given context-reftable-reject-unknown-block: a newer table with HEAD followed by "g" and an older table with "refs/heads/z"
    When context-reftable-reject-unknown-block: the byte at the newer table's "section boundary" is replaced with "X"
    Then context-reftable-reject-unknown-block: lookup of "refs/heads/z" in the "newer table" reports "unreadable"

  Scenario: Do not read an older value after an unknown first block
    Given context-reftable-reject-unknown-block: a newer table with HEAD followed by "footer" and an older table with "refs/heads/z"
    When context-reftable-reject-unknown-block: the byte at the newer table's "first block" is replaced with "X"
    Then context-reftable-reject-unknown-block: lookup of "refs/heads/z" in the "stack" reports "unreadable"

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
