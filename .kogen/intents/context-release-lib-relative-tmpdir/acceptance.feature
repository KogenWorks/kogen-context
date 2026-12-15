Feature: Release builds accept a relative TMPDIR
  This feature regresses `mkdir -p reltmp && TMPDIR=reltmp sh scripts/release-check.sh` on 5e0f3b68f56bf83d81e2cb90ffc74909eb21b3cb, where the release check exited 1 with `release-check.sh: builds of 5e0f3b68f56bf83d81e2cb90ffc74909eb21b3cb in two directories differ` after building both copies.
  The tagged scenario exercises `TMPDIR=reltmp sh scripts/release.sh <tag>` with a local fixture tag.

  Scenario: Check HEAD with a relative TMPDIR
    Given context-release-lib-relative-tmpdir: an isolated committed checkout with an existing empty directory "reltmp"
    When context-release-lib-relative-tmpdir: I run TMPDIR=reltmp sh scripts/release-check.sh
    Then context-release-lib-relative-tmpdir: it exits with status 0
    And context-release-lib-relative-tmpdir: stdout begins with "release check passed:"
    And context-release-lib-relative-tmpdir: the build created its temporary directory inside "reltmp" and removed it on exit

  Scenario: Build a local tag with a relative TMPDIR
    Given context-release-lib-relative-tmpdir: an isolated committed checkout with an existing empty directory "reltmp"
    And context-release-lib-relative-tmpdir: HEAD has the local tag "relative-tmpdir"
    When context-release-lib-relative-tmpdir: I run TMPDIR=reltmp sh scripts/release.sh relative-tmpdir
    Then context-release-lib-relative-tmpdir: it exits with status 0
    And context-release-lib-relative-tmpdir: "target/kogen-context-release/relative-tmpdir" contains the executable release binary for "relative-tmpdir" and its "SHA256SUMS"
