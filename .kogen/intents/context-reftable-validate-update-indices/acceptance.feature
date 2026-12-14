Feature: Validate reftable update indices
  This feature exercises lookup on fresh fixture bytes. The two reported
  reproductions on main (f52497b) were run with
  cargo test --bin kogen-context repro_reftable_ -- --nocapture:
  repro_reftable_update_index_bounds (min>max lookup_is_some=true) and
  repro_reftable_update_delta_exceeds_max (delta>max lookup_is_some=true).

  Scenario: Reject inverted header bounds
    Given context-reftable-validate-update-indices: a version 1 table with minimum "256", maximum "255" and HEAD delta "0"
    Then context-reftable-validate-update-indices: lookup of "HEAD" reports "unreadable"

  Scenario: Reject an update index above the maximum
    Given context-reftable-validate-update-indices: a version 2 table with minimum "255", maximum "257" and HEAD delta "3"
    Then context-reftable-validate-update-indices: lookup of "HEAD" reports "unreadable"

  Scenario: Reject overflow when adding the delta
    Given context-reftable-validate-update-indices: a version 1 table with minimum "18446744073709551614", maximum "18446744073709551615" and HEAD delta "2"
    Then context-reftable-validate-update-indices: lookup of "HEAD" reports "unreadable"

  Scenario: Reject an invalid delta on a nonmatching record
    Given context-reftable-validate-update-indices: a version 1 table with minimum "255", maximum "257" and HEAD delta "4294967296"
    Then context-reftable-validate-update-indices: lookup of "refs/heads/z" reports "unreadable"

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
