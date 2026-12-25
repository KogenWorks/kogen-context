Feature: Git search index, working-tree overlay, and cache safety

  Scenario: Cold Git search creates cache outside checkout and matches plain scan byte for byte
    Given a Git checkout with committed files
    When I run an indexed search for "render"
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And the cache holds the commit index and tree snapshot for HEAD
    And the Git checkout including .git is unchanged

  Scenario: Warm search reuses the cache without writing and succeeds without git on PATH
    Given a Git checkout with committed files
    When I run an indexed search for "render"
    And I snapshot the cache state
    And I run an indexed search for "render" with git unavailable
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And the cache state is unchanged
    And warm search without git skips "src/other.go" when the cached snapshot trusts its stat

  Scenario: Working-tree edits, additions, and deletions appear immediately without cache rewrites
    Given a Git checkout with committed files
    When I run an indexed search for "render"
    And I snapshot the cache state
    And I edit "README.md" to "no match here"
    And I edit "src/other.go" to "package view\nfunc other() { render() }"
    And I add file "src/added.go" with content "package p\nfunc added() { render() }\n"
    And I delete file "src/list.go"
    And I run an indexed search for "render"
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And the packet matches are exactly "src/added.go:2,src/other.go:2,src/view.go:3"
    And the cache state is unchanged

  Scenario: Moving HEAD to a new commit returns the new revision matches and indexes the new commit
    Given a Git checkout with committed files
    When I run an indexed search for "render"
    And I remember HEAD as commit "first"
    And I delete file "src/list.go"
    And I add file "src/next.go" with content "package p\nvar x = render\n"
    And I commit all changes in the Git checkout
    And I remember HEAD as commit "second"
    And I run an indexed search for "render"
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And the packet matches are exactly "README.md:1,src/next.go:2,src/view.go:3"
    And the cache holds commit indexes for both "first" and "second"

  Scenario: Truncated index and snapshot files are repaired automatically
    Given a Git checkout with committed files
    When I run an indexed search for "render"
    And I truncate the HEAD commit index and tree snapshot by 1 byte
    And I run an indexed search for "render"
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And the cache holds the commit index and tree snapshot for HEAD

  Scenario: Cache resolving inside the checkout top directory is refused
    Given a Git checkout with committed files
    When I run a search for "render" with cache directed inside the checkout via symlink
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And no index files were written inside the checkout

  Scenario: Unwritable cache and missing git on a cold search fall back cleanly to scanning
    Given a Git checkout with committed files
    When I run an indexed search for "render" with git unavailable
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"
    And the cache is empty
    When I run a search for "render" with an unwritable cache
    Then the command exits with status 0
    And stderr is empty
    And the search output is byte-identical to a plain unindexed scan for "render"

  Scenario: Cache writes prune regular index files older than 7 days while keeping active files and symlinks
    Given a Git checkout with committed files
    And the cache contains a stale commit file, a stale tree file, and a stale symlink
    When I run an indexed search for "render"
    Then the command exits with status 0
    And the stale regular index files were pruned
    And the stale symlink is preserved
    And the cache holds the commit index and tree snapshot for HEAD
