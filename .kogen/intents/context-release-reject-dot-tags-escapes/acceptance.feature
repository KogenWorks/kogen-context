Feature: Reject dot release tags and print diagnostics literally

  Scenario: Reject a single dot before Git
    When context-release-reject-dot-tags-escapes: I run "scripts/release.sh" with tag "." in a checkout with no tags
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: tag name must match [A-Za-z0-9._-]+: .", without Git rev-parse

  Scenario: Reject a double dot before Git
    When context-release-reject-dot-tags-escapes: I run "scripts/release.sh" with tag ".." in a checkout with no tags
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: tag name must match [A-Za-z0-9._-]+: ..", without Git rev-parse

  Scenario: Reject a backslash in a tag without expanding it
    When context-release-reject-dot-tags-escapes: I run "scripts/release.sh" with tag "bad\ntag" in a checkout with no tags
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: tag name must match [A-Za-z0-9._-]+: bad\ntag", without Git rev-parse

  Scenario: Look up a version tag
    When context-release-reject-dot-tags-escapes: I run "scripts/release.sh" with tag "v0.1.0" in a checkout with no tags
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: no such tag: v0.1.0", after Git rev-parse

  Scenario: Look up a tag with mixed separators
    When context-release-reject-dot-tags-escapes: I run "scripts/release.sh" with tag "release-1_2.3" in a checkout with no tags
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: no such tag: release-1_2.3", after Git rev-parse

  Scenario: Print a backslash escape literally through fail
    When context-release-reject-dot-tags-escapes: I source "scripts/release-lib.sh" as "release.sh" and call fail with "bad\ntag"
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: bad\ntag"

  Scenario: Print leading -n literally through fail
    When context-release-reject-dot-tags-escapes: I source "scripts/release-lib.sh" as "release.sh" and call fail with "-n"
    Then context-release-reject-dot-tags-escapes: it exits 1 with empty stdout and stderr line "release.sh: -n"
