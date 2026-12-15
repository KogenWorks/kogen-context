Feature: Validate Crane replay prerequisites
  This feature runs the actual replay script from a separate caller directory with an isolated PATH and no network.

  Scenario: Reject the reported nonexistent binary
    Given context-crane-replay-validate-binary: a caller directory with all replay tools
    And context-crane-replay-validate-binary: the path "/nonexistent/binary" is absent
    When context-crane-replay-validate-binary: replay runs with the binary argument "/nonexistent/binary"
    Then context-crane-replay-validate-binary: replay exits 1 with "crane-replay.sh: /nonexistent/binary is not an executable file" on stderr and never invokes git

  Scenario: Reject a non-executable regular file
    Given context-crane-replay-validate-binary: a caller directory with all replay tools
    And context-crane-replay-validate-binary: a non-executable regular file named "context binary" in that directory
    When context-crane-replay-validate-binary: replay runs with the binary argument "context binary"
    Then context-crane-replay-validate-binary: replay exits 1 with "crane-replay.sh: <resolved-binary> is not an executable file" on stderr and never invokes git

  Scenario: Reject a directory
    Given context-crane-replay-validate-binary: a caller directory with all replay tools
    And context-crane-replay-validate-binary: a directory named "context binary" in that directory
    When context-crane-replay-validate-binary: replay runs with the binary argument "context binary"
    Then context-crane-replay-validate-binary: replay exits 1 with "crane-replay.sh: <resolved-binary> is not an executable file" on stderr and never invokes git

  Scenario: Invoke the relative binary from the caller directory
    Given context-crane-replay-validate-binary: a caller directory with all replay tools
    And context-crane-replay-validate-binary: an executable regular file named "context binary" in that directory
    When context-crane-replay-validate-binary: replay runs with the binary argument "context binary"
    Then context-crane-replay-validate-binary: replay exits 0 and invokes the file by its resolved absolute path with argument "request"

  Scenario: Reject missing git before repository setup
    Given context-crane-replay-validate-binary: a caller directory with every replay tool except "git"
    And context-crane-replay-validate-binary: an executable regular file named "context binary" in that directory
    When context-crane-replay-validate-binary: replay runs with the absolute path to "context binary"
    Then context-crane-replay-validate-binary: replay exits 1 with "crane-replay.sh: git is needed and was not found" on stderr and never invokes git

  Scenario: Reject missing tar before repository setup
    Given context-crane-replay-validate-binary: a caller directory with every replay tool except "tar"
    And context-crane-replay-validate-binary: an executable regular file named "context binary" in that directory
    When context-crane-replay-validate-binary: replay runs with the absolute path to "context binary"
    Then context-crane-replay-validate-binary: replay exits 1 with "crane-replay.sh: tar is needed and was not found" on stderr and never invokes git

  Scenario: Reject missing python3 before repository setup
    Given context-crane-replay-validate-binary: a caller directory with every replay tool except "python3"
    And context-crane-replay-validate-binary: an executable regular file named "context binary" in that directory
    When context-crane-replay-validate-binary: replay runs with the absolute path to "context binary"
    Then context-crane-replay-validate-binary: replay exits 1 with "crane-replay.sh: python3 is needed and was not found" on stderr and never invokes git
