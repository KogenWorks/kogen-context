Feature: Validate reftable restart offsets
  This feature preserves valid ref block lookup with restart tables of zero,
  single, or multiple increasing offsets.

  Scenario: Accept the last byte in the numerical offset range
    This checks the upper-adjacent byte for numeric range validation only,
    not whether the offset points to the start of a record.
    Given context-reftable-validate-restart-offsets: a ref block with layout "first single" and restart offsets "54"
    Then context-reftable-validate-restart-offsets: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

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
