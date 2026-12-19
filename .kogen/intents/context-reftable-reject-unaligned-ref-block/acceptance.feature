Feature: Reject an unaligned second reftable ref block
  This feature preserves valid zero-padded second ref block lookup and unpadded
  ref section endings.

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
