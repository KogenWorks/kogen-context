Feature: Verify the repeated reftable footer header
  This feature replays the reported first-footer-magic-byte flip at len-(24+44).
  The historical run returned Some("c1bb7dbd532b0ca06210e286629549f1cc086b41") instead of None;
  the scenarios obtain the exact commit ID of each fresh fixture from Git.

  Scenario: Validate the entire v1 footer header
    Given context-reftable-verify-footer-header: a Git reftable checkout using "sha1" with version 1 and a 24-byte header
    Then context-reftable-verify-footer-header: an intact table resolves HEAD to the exact Git commit ID
    When context-reftable-verify-footer-header: each byte of the newest table's repeated footer header is flipped in isolation
    Then context-reftable-verify-footer-header: every corrupted table reports "unresolved" for HEAD

  Scenario: Validate the entire v2 footer header
    Given context-reftable-verify-footer-header: a Git reftable checkout using "sha256" with version 2 and a 28-byte header
    Then context-reftable-verify-footer-header: an intact table resolves HEAD to the exact Git commit ID
    When context-reftable-verify-footer-header: each byte of the newest table's repeated footer header is flipped in isolation
    Then context-reftable-verify-footer-header: every corrupted table reports "unresolved" for HEAD
