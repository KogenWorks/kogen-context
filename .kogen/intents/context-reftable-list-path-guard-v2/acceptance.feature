Feature: Reject non-name entries in reftable lists
  On main at 5e3a58c, moving a real table to .git/outside.ref and listing it as ../outside.ref or by its absolute path made git::read_head(&git_dir) return Some(commit) instead of None.
  These scenarios use the real read_head with Git unavailable to the observer. Git supplies the expected commit id before the list is edited.

  Background:
    Given context-reftable-list-path-guard-v2: a packed reftable checkout with a known HEAD

  Scenario: Reject a parent-relative table path
    When context-reftable-list-path-guard-v2: the real table is moved and listed as "../outside.ref"
    Then context-reftable-list-path-guard-v2: HEAD is unresolved

  Scenario: Reject a nested table path
    Even though sub/table.ref stays within reftable, it is not a plain file name.
    When context-reftable-list-path-guard-v2: the real table is moved and listed as "sub/table.ref"
    Then context-reftable-list-path-guard-v2: HEAD is unresolved

  Scenario: Reject an absolute table path
    When context-reftable-list-path-guard-v2: the real table is moved and listed by its absolute path
    Then context-reftable-list-path-guard-v2: HEAD is unresolved

  Scenario: Reject a backslash in a listed name
    The moved table is a file named sub\table.ref on the supported Unix host, not a file in a subdirectory.
    When context-reftable-list-path-guard-v2: the real table is moved and listed as a name with a backslash
    Then context-reftable-list-path-guard-v2: HEAD is unresolved

  Scenario: A current-directory entry invalidates the whole list
    When context-reftable-list-path-guard-v2: the entry "." is appended to the valid table list
    Then context-reftable-list-path-guard-v2: HEAD is unresolved

  Scenario: A parent-directory entry invalidates the whole list
    When context-reftable-list-path-guard-v2: the entry ".." is appended to the valid table list
    Then context-reftable-list-path-guard-v2: HEAD is unresolved

  Scenario: Preserve plain names with padding and blank lines
    When context-reftable-list-path-guard-v2: the table is listed as "two..dots.ref" with padding and blank lines
    Then context-reftable-list-path-guard-v2: HEAD still resolves to the exact Git commit id
