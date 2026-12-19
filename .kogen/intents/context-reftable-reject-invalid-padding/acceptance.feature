Feature: Reject invalid reftable padding
  This feature preserves valid aligned zero-padding lookup behavior at the
  footer and before a second ref block.

  Scenario: Accept zero padding ending exactly at the footer
    Given context-reftable-reject-invalid-padding: a reftable with "zero padding to footer"
    Then context-reftable-reject-invalid-padding: lookup of "refs/heads/z" reports "absent"

  Scenario: Continue lookup after zero padding before the footer
    Given context-reftable-reject-invalid-padding: a reftable with "zero padding to a second ref block"
    Then context-reftable-reject-invalid-padding: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"
    And context-reftable-reject-invalid-padding: lookup of "refs/heads/zz" reports "absent"
