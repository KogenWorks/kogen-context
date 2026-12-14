Feature: Reject invalid reftable padding
  This feature distinguishes an unreadable table from a missing ref when lookup reaches aligned padding. The reported reproduction on main (8228b96) was `cargo test --bin kogen-context reftable::tests::repro_padding_past_footer_and_nonzero_padding`, with `expected None for padding past footer, got is_some=true`.
  The table declares 64-byte alignment and its first ref block ends at byte offset 60. The short layout starts the footer at 63; the interior-byte layout starts it at 64 and has a nonzero byte at 62. In both, the first byte after the block is zero. In the valid layouts, `base <= footer` and all padding bytes are zero.

  Scenario: Reject alignment that crosses the footer
    Given context-reftable-reject-invalid-padding: a reftable with "short of alignment"
    Then context-reftable-reject-invalid-padding: lookup of "refs/heads/z" reports "unreadable"

  Scenario: Reject a nonzero byte inside padding
    Given context-reftable-reject-invalid-padding: a reftable with "nonzero inside padding"
    Then context-reftable-reject-invalid-padding: lookup of "refs/heads/z" reports "unreadable"

  Scenario: Accept zero padding ending exactly at the footer
    Given context-reftable-reject-invalid-padding: a reftable with "zero padding to footer"
    Then context-reftable-reject-invalid-padding: lookup of "refs/heads/z" reports "absent"

  Scenario: Continue lookup after zero padding before the footer
    Given context-reftable-reject-invalid-padding: a reftable with "zero padding to a second ref block"
    Then context-reftable-reject-invalid-padding: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"
    And context-reftable-reject-invalid-padding: lookup of "refs/heads/zz" reports "absent"
