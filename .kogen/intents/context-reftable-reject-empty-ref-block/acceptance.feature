Feature: Reject empty reftable ref blocks
  This feature reproduces the version 1 first-block bytes [b'r', 0, 0, 30, 0, 0]
  where records_end == pos + 4. On main (f39f2c0e), the reported command
  cargo test --locked --offline repro_empty_ref_block_accepted -- --nocapture
  printed repro_empty_ref_block is_some=true instead of returning None.

  Scenario: Reject an empty first ref block
    Given context-reftable-reject-empty-ref-block: a version 1 table with an empty first ref block
    Then context-reftable-reject-empty-ref-block: lookup of "HEAD" reports "unreadable"

  Scenario: Reject an empty ref block after a valid block
    Given context-reftable-reject-empty-ref-block: a version 1 table with a valid ref block followed by an empty ref block
    Then context-reftable-reject-empty-ref-block: lookup of "refs/heads/z" reports "unreadable"

  Scenario: Reject a later empty block despite an earlier hit
    Given context-reftable-reject-empty-ref-block: a version 1 table with a valid ref block followed by an empty ref block
    Then context-reftable-reject-empty-ref-block: lookup of "HEAD" reports "unreadable"

  Scenario: Reject a later empty block despite an earlier ordered miss
    Given context-reftable-reject-empty-ref-block: a version 1 table with a valid ref block followed by an empty ref block
    Then context-reftable-reject-empty-ref-block: lookup of "AAA" reports "unreadable"

  Scenario: Report absence in a table with no ref blocks
    Given context-reftable-reject-empty-ref-block: a version 1 table with only a header and footer
    Then context-reftable-reject-empty-ref-block: lookup of "HEAD" reports "absent"

  Scenario: Keep hits and misses in a one-record ref block
    Given context-reftable-reject-empty-ref-block: a version 1 table with one ref block containing HEAD
    Then context-reftable-reject-empty-ref-block: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"
    And context-reftable-reject-empty-ref-block: lookup of "refs/heads/z" reports "absent"

  Scenario: Resolve a later record in a multi-record ref block
    Given context-reftable-reject-empty-ref-block: a version 1 table with one ref block containing HEAD and refs/heads/z
    Then context-reftable-reject-empty-ref-block: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"
