Feature: Validate reftable update indices
  This feature preserves valid ref lookup across in-range update indices for
  version 1 and version 2 tables.

  Scenario: Resolve a zero-range table
    Given context-reftable-validate-update-indices: a version 1 table with minimum "0", maximum "0" and HEAD delta "0"
    Then context-reftable-validate-update-indices: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

  Scenario: Resolve an update index at the maximum
    Given context-reftable-validate-update-indices: a version 2 table with minimum "255", maximum "257" and HEAD delta "2"
    Then context-reftable-validate-update-indices: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111111111111111111111111111"

  Scenario Outline: Resolve other in-range update indices
    Given context-reftable-validate-update-indices: a version 1 table with minimum "<min>", maximum "<max>" and HEAD delta "<delta>"
    Then context-reftable-validate-update-indices: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

    Examples:
      | min                  | max                  | delta      |
      | 255                  | 257                  | 0          |
      | 255                  | 257                  | 1          |
      | 18446744073709551614 | 18446744073709551615 | 1          |
      | 1                    | 4294967298           | 4294967296 |
