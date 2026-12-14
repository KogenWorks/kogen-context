Feature: Reject empty reftable names and symbolic targets
  This feature replays the two malformed records reported on main (f52497be)
  by cargo test --locked --offline repro_empty_symbolic_and_name -- --nocapture:
  OBSERVED empty_sym=true empty_name=true.
  The old lookup returned Some(Some(Value::Symbolic([]))) for HEAD's empty
  target and Some(None) for a table with an empty ref name.

  Scenario: Reject an empty decoded ref name
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "deletion" record named ""
    Then context-reftable-reject-empty-name-and-symref: lookup of "HEAD" reports "unreadable"

  Scenario: Reject the empty symbolic target of HEAD
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "empty symbolic" record named "HEAD"
    Then context-reftable-reject-empty-name-and-symref: lookup of "HEAD" reports "unreadable"

  Scenario: Reject an encountered empty symbolic target for a different ref
    Given context-reftable-reject-empty-name-and-symref: a reftable with one "empty symbolic" record named "HEAD"
    Then context-reftable-reject-empty-name-and-symref: lookup of "refs/heads/z" reports "unreadable"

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
