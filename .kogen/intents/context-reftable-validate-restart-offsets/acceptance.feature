Feature: Validate reftable restart offsets
  On main (f39f2c0e), cargo test repro_corrupt_restart_offset_accepted -- --nocapture
  reproduced corrupt_restart_offset is_some=true for aligned_table(&[], false)
  with base=0, pos=24, records_end=55 and the offset changed to 10 or 999.
  The first single layout recreates that table; the lookup of HEAD used to
  resolve a direct ID instead of returning outer None (unreadable).

  Scenario Outline: Reject the reported corrupt offset <offset>
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets "<offset>"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "unreadable"

    Examples:
      | offset |
      | 10     |
      | 999    |

  Scenario: Reject the byte immediately before the first block record region
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets "27"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "unreadable"

  Scenario: Reject the first byte of the restart table
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets "55"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "unreadable"

  Scenario: Reject an offset whose high byte puts it past the records
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets "65564"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "unreadable"

  Scenario: Accept the last byte in the numerical offset range
    This checks the upper-adjacent byte for numeric range validation only,
    not whether the offset points to the start of a record.
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets "54"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

  Scenario: Reject duplicate in-range offsets even for a first-record hit
    Given context-reftable-validate-restart-offsets: a ref block with layout "first multi" and restart offsets "28,28"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "unreadable"

  Scenario: Reject decreasing in-range offsets in an aligned block
    Given context-reftable-validate-restart-offsets: a ref block with layout "aligned second" and restart offsets "39,4"
    Then context-reftable-validate-restart-offsets: lookup of "refs/heads/y" reports "unreadable"

  Scenario Outline: Reject an offset outside the aligned block record region
    Given context-reftable-validate-restart-offsets: a ref block with layout "aligned second" and restart offsets "<offsets>"
    Then context-reftable-validate-restart-offsets: lookup of "refs/heads/y" reports "unreadable"

    Examples:
      | offsets |
      | 3,39    |
      | 4,74    |

  Scenario: Resolve refs in a first block with increasing offsets
    Given context-reftable-validate-restart-offsets: a ref block with layout "first multi" and restart offsets "28,55"
    Then context-reftable-validate-restart-offsets: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"

  Scenario: Resolve refs in an aligned block with increasing offsets
    Given context-reftable-validate-restart-offsets: a ref block with layout "aligned second" and restart offsets "4,39"
    Then context-reftable-validate-restart-offsets: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"
    And context-reftable-validate-restart-offsets: lookup of "refs/heads/zz" reports "absent"

  Scenario: Resolve a first block with no restarts
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets ""
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

  Scenario: Resolve an aligned block with no restarts
    Given context-reftable-validate-restart-offsets: a ref block with layout "aligned second" and restart offsets ""
    Then context-reftable-validate-restart-offsets: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"

  Scenario: Keep a lookup that stops before an unread later block
    Given context-reftable-validate-restart-offsets: a ref block with layout "aligned second" and restart offsets "39,4"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"
