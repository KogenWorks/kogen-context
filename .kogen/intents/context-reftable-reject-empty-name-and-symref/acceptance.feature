Feature: Reject empty reftable names and symbolic targets
  This feature preserves valid record lookup behavior for deletions, direct
  object IDs, peeled records, and symbolic targets.

  Scenario: Keep a valid deletion
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "deletion" record named "HEAD"
    Then context-reftable-reject-empty-name-and-symref: lookup of "HEAD" reports "deleted"

  Scenario: Keep a valid object ID
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "object ID" record named "HEAD"
    Then context-reftable-reject-empty-name-and-symref: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

  Scenario: Keep the primary ID of a valid peeled record
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "peeled object ID" record named "HEAD"
    Then context-reftable-reject-empty-name-and-symref: lookup of "HEAD" reports "id 1111111111111111111111111111111111111111"

  Scenario: Keep a valid symbolic target
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "symbolic" record named "HEAD"
    Then context-reftable-reject-empty-name-and-symref: lookup of "HEAD" reports 'symbolic "refs/heads/z"'
