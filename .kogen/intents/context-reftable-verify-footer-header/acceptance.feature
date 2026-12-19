Feature: Verify the repeated reftable footer header
  This feature preserves intact v1 (sha1) and v2 (sha256) Git reftable HEAD
  resolution without Git.

  Scenario: Validate the entire v1 footer header
    Given context-reftable-verify-footer-header: a Git reftable checkout using "sha1" with version 1 and a 24-byte header
    Then context-reftable-verify-footer-header: an intact table resolves HEAD to the exact Git commit ID

  Scenario: Validate the entire v2 footer header
    Given context-reftable-verify-footer-header: a Git reftable checkout using "sha256" with version 2 and a 28-byte header
    Then context-reftable-verify-footer-header: an intact table resolves HEAD to the exact Git commit ID
