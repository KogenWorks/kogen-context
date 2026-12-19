Feature: Remove defensive reftable structure checks
  This feature verifies that the malformed-structure guards in
  src/index/reftable.rs lookup and their 10 unit tests are removed, while valid
  reftable lookups, bounds-checked unreadable inputs, and the 4 valid-table unit
  tests remain intact.

  Scenario: Empty ref blocks, restart offsets, update indices and footer headers are not rejected
    Given simplify-kogen-context: the reftable lookup observer is compiled
    Then simplify-kogen-context: lookup of "HEAD" on "empty first ref block" reports "absent"
    And simplify-kogen-context: lookup of "HEAD" on "corrupt restart offset" reports "id 1111111111111111111111111111111111111111"
    And simplify-kogen-context: lookup of "HEAD" on "inverted update-index bounds" reports "id 1111111111111111111111111111111111111111"
    And simplify-kogen-context: lookup of "HEAD" on "update-index delta above max" reports "id 1111111111111111111111111111111111111111"
    And simplify-kogen-context: lookup of "HEAD" on "mismatched footer header" reports "id 1111111111111111111111111111111111111111"

  Scenario: Empty names, empty symbolic targets, alignment, padding and unknown trailing blocks are not rejected
    Given simplify-kogen-context: the reftable lookup observer is compiled
    Then simplify-kogen-context: lookup of "HEAD" on "empty ref name" reports "absent"
    And simplify-kogen-context: lookup of "HEAD" on "empty symbolic target" reports 'symbolic ""'
    And simplify-kogen-context: lookup of "refs/heads/z" on "unaligned second ref block" reports "id 2222222222222222222222222222222222222222"
    And simplify-kogen-context: lookup of "refs/heads/z" on "nonzero aligned padding" reports "absent"
    And simplify-kogen-context: lookup of "refs/heads/z" on "short aligned padding" reports "absent"
    And simplify-kogen-context: lookup of "refs/heads/z" on "unknown block after refs" reports "absent"

  Scenario: Removed guard unit tests are absent and valid-table unit tests pass
    Given simplify-kogen-context: the reftable unit test list from cargo test
    Then simplify-kogen-context: the 10 removed guard unit tests are absent
    And simplify-kogen-context: the 4 valid-table unit tests are present and pass

  Scenario: Valid reftable lookup and bounds-checked rejections remain intact
    Given simplify-kogen-context: the reftable lookup observer is compiled
    Then simplify-kogen-context: a real Git reftable checkout resolves HEAD without Git
    And simplify-kogen-context: lookup of "HEAD" on "bad magic" reports "unreadable"
