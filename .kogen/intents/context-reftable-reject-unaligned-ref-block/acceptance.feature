Feature: Reject an unaligned second reftable ref block
  This feature replays the reported aligned_table(&[], true) layout:
  the first ref block ends at 60 and the declared alignment is 64.
  On main (f52497b), cargo test --locked --offline repro_unaligned_second_ref_block -- --nocapture
  failed with `expected None for unaligned second ref block, got Some(_)`.

  Scenario: Reject the ref block before the aligned boundary
    Given context-reftable-reject-unaligned-ref-block: a reftable with "unaligned second ref" at the first ref block boundary
    Then context-reftable-reject-unaligned-ref-block: lookup of "refs/heads/z" reports "unreadable"

  Scenario: Find the ref block after zero padding
    Given context-reftable-reject-unaligned-ref-block: a reftable with "zero-padded second ref" at the first ref block boundary
    Then context-reftable-reject-unaligned-ref-block: lookup of "refs/heads/z" reports "id 2222222222222222222222222222222222222222"

  Scenario Outline: Accept an unpadded end of the ref section
    Given context-reftable-reject-unaligned-ref-block: a reftable with "<ending>" at the first ref block boundary
    Then context-reftable-reject-unaligned-ref-block: lookup of "refs/heads/z" reports "absent"
    And context-reftable-reject-unaligned-ref-block: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

    Examples:
      | ending |
      | footer |
      | i      |
      | o      |
      | g      |
