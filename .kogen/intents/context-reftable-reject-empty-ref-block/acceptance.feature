Feature: Reject empty reftable ref blocks
  This feature preserves valid table lookup behavior for tables without ref
  blocks and for nonempty single- and multi-record ref blocks.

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
