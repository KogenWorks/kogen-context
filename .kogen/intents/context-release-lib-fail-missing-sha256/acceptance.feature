Feature: Fail release checksum errors

  Scenario: Reject a missing file
    Given context-release-lib-fail-missing-sha256: an isolated PATH with only "sha256sum" as its hash tool
    When context-release-lib-fail-missing-sha256: sha256_of hashes "/nonexistent/file"
    Then context-release-lib-fail-missing-sha256: hashing fails with empty stdout

  Scenario: Reject an unreadable regular file
    Given context-release-lib-fail-missing-sha256: an isolated PATH with only "sha256sum" as its hash tool
    And context-release-lib-fail-missing-sha256: the regular file "digest input" is unreadable
    When context-release-lib-fail-missing-sha256: sha256_of hashes "digest input"
    Then context-release-lib-fail-missing-sha256: hashing fails with empty stdout

  Scenario: Report missing hash tools
    Given context-release-lib-fail-missing-sha256: an isolated PATH with cut and tr but no hash tool
    When context-release-lib-fail-missing-sha256: sha256_of hashes "scripts/release-lib.sh"
    Then context-release-lib-fail-missing-sha256: hashing fails with empty stdout and an error on stderr

  Scenario: Hash with sha256sum
    Given context-release-lib-fail-missing-sha256: an isolated PATH with only "sha256sum" as its hash tool
    And context-release-lib-fail-missing-sha256: the regular file "digest input" contains exactly "abc"
    When context-release-lib-fail-missing-sha256: sha256_of hashes "digest input"
    Then context-release-lib-fail-missing-sha256: hashing succeeds with digest "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

  Scenario: Hash with shasum alone
    Given context-release-lib-fail-missing-sha256: an isolated PATH with only "shasum" as its hash tool
    And context-release-lib-fail-missing-sha256: the regular file "digest input" contains exactly "abc"
    When context-release-lib-fail-missing-sha256: sha256_of hashes "digest input"
    Then context-release-lib-fail-missing-sha256: hashing succeeds with digest "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

  Scenario: Stop the release pipeline on hash failure
    Given context-release-lib-fail-missing-sha256: a release-check run whose only hash tool refuses the built binary
    When context-release-lib-fail-missing-sha256: scripts/release-check.sh runs
    Then context-release-lib-fail-missing-sha256: the release fails through fail without printing a success line
