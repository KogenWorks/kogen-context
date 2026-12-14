Feature: Ignore blank lines in reftable lists
  The reported main-branch reproduction used cargo test --bin kogen-context repro_tables_list_blank_line -- --nocapture.
  Appending one blank line to .git/reftable/tables.list produced: BEFORE=Some("22852127efb52664707fddf9e9db81fe00ece597") AFTER=None
  The regression below performs the same edit on a local fixture whose expected commit id comes from Git before the edit.

  Scenario: Appending a blank line preserves HEAD
    Given context-reftable-ignore-blank-lines: a reftable checkout whose HEAD resolves to its Git commit id
    When context-reftable-ignore-blank-lines: the table list contains "an appended blank line"
    Then context-reftable-ignore-blank-lines: HEAD still resolves to that exact commit id

  Scenario: Interspersed blank and whitespace-only lines preserve HEAD
    Given context-reftable-ignore-blank-lines: a reftable checkout whose HEAD resolves to its Git commit id
    When context-reftable-ignore-blank-lines: the table list contains "interspersed blank and whitespace-only lines"
    Then context-reftable-ignore-blank-lines: HEAD still resolves to that exact commit id

  Scenario: CRLF and surrounding whitespace preserve HEAD
    Given context-reftable-ignore-blank-lines: a reftable checkout whose HEAD resolves to its Git commit id
    When context-reftable-ignore-blank-lines: the table list contains "CRLF endings and padded table names"
    Then context-reftable-ignore-blank-lines: HEAD still resolves to that exact commit id

  Scenario: A missing listed table leaves HEAD unresolved
    Given context-reftable-ignore-blank-lines: a reftable checkout whose HEAD resolves to its Git commit id
    When context-reftable-ignore-blank-lines: the table list contains "a missing table"
    Then context-reftable-ignore-blank-lines: HEAD is unresolved

  Scenario: An unreadable listed table leaves HEAD unresolved
    Given context-reftable-ignore-blank-lines: a reftable checkout whose HEAD resolves to its Git commit id
    When context-reftable-ignore-blank-lines: the table list contains "an unreadable table"
    Then context-reftable-ignore-blank-lines: HEAD is unresolved
