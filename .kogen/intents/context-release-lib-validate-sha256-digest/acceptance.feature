Feature: Validate release SHA-256 digests

  Scenario: Reject the reported non-digest output
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "sha256sum" exits 0 and prints "not-a-hash -"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits nonzero with empty stdout

  Scenario: Reject empty tool output
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "sha256sum" exits 0 and prints ""
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits nonzero with empty stdout

  Scenario: Reject a non-hex digit in a 64-character field
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "sha256sum" exits 0 and prints "ga7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad -"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits nonzero with empty stdout

  Scenario: Reject a field one digit too short
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "sha256sum" exits 0 and prints "a7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad -"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits nonzero with empty stdout

  Scenario: Reject a field one digit too long
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "sha256sum" exits 0 and prints "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad0 -"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits nonzero with empty stdout

  Scenario: Normalize an uppercase digest followed by a dash
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "sha256sum" exits 0 and prints "BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD  -"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits 0 with digest "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

  Scenario: Normalize a mixed-case digest followed by a tab and a filename
    Given context-release-lib-validate-sha256-digest: a file named "f" containing "abc"
    And context-release-lib-validate-sha256-digest: "shasum" exits 0 and prints "BA7816BF8F01CFEA414140DE5DAE2223b00361a396177a9cb410ff61f20015ad\tf"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits 0 with digest "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

  Scenario: Keep hashing a filename containing a backslash
    Given context-release-lib-validate-sha256-digest: a file named "with\backslash" containing "abc"
    When context-release-lib-validate-sha256-digest: sha256_of hashes the file
    Then context-release-lib-validate-sha256-digest: sha256_of exits 0 with digest "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
