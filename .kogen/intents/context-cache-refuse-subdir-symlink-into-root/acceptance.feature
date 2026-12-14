Feature: Refuse unsafe index cache directories
  This feature checks cache selection directly; a cache that is accepted but fails to publish is not a refusal.

  Background:
    Given context-cache-refuse-subdir-symlink-into-root: a temporary parent with a root and a sibling cache directory

  Scenario: Refuse index-v1 linked to an existing directory inside root
    This is the layout from repro_index_v1_symlink_to_existing_root_dir, where an accepted cache previously let a publication of b"data" create root/sub/commits/deadbeef. The refusal must happen before any publication.
    Given context-cache-refuse-subdir-symlink-into-root: the directory "root/sub" exists
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/index-v1" points to "root/sub"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

  Scenario: Refuse commits linked to an existing directory inside root
    Given context-cache-refuse-subdir-symlink-into-root: the directory "root/sub" exists
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/index-v1/commits" points to "root/sub"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

  Scenario: Refuse trees linked to an existing directory inside root
    Given context-cache-refuse-subdir-symlink-into-root: the directory "root/sub" exists
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/index-v1/trees" points to "root/sub"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

  Scenario Outline: Refuse a dangling index directory link into root
    Given context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/<directory>" points to "root/missing"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

    Examples:
      | directory        |
      | index-v1         |
      | index-v1/commits |
      | index-v1/trees   |

  Scenario: Refuse a chain to a dangling destination inside root
    Given context-cache-refuse-subdir-symlink-into-root: the symbolic link "alias" points to "root/missing"
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/index-v1/trees" points to "alias"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

  Scenario Outline: Refuse an index directory linked to root itself
    Given context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/<directory>" points to "root"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

    Examples:
      | directory        |
      | index-v1         |
      | index-v1/commits |
      | index-v1/trees   |

  Scenario: Refuse index-v1 linked to root even when both children resolve outside
    Given context-cache-refuse-subdir-symlink-into-root: the directory "root-sibling" exists
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "root/commits" points to "root-sibling"
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "root/trees" points to "root-sibling"
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/index-v1" points to "root"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

  Scenario Outline: Refuse a loop at an index directory
    Given context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/<directory>" points to "loop"
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "loop" points to "kogen-context/<directory>"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "None"

    Examples:
      | directory        |
      | index-v1         |
      | index-v1/commits |
      | index-v1/trees   |

  Scenario: Accept a cache with missing index directories
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "Some"

  Scenario: Accept index directories that resolve outside root
    Given context-cache-refuse-subdir-symlink-into-root: the directory "root-sibling/commit-store" exists
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "root-sibling/commits" points to "root-sibling/commit-store"
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "root-sibling/trees" points to "root-sibling/missing"
    And context-cache-refuse-subdir-symlink-into-root: the symbolic link "kogen-context/index-v1" points to "root-sibling"
    When context-cache-refuse-subdir-symlink-into-root: Cache::at checks the cache against the root
    Then context-cache-refuse-subdir-symlink-into-root: no files or directories are created inside the root
    Then context-cache-refuse-subdir-symlink-into-root: Cache::at returns "Some"
