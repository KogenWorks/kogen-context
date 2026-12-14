Feature: Resolve cache directory symlinks before checking the root
  The reported call `Cache::at(&d.join("link/kogen-context"), &root)` returned
  `Some(".../link/kogen-context")` instead of `None` when `link -> app/missing`.

  Background:
    Given context-cache-refuse-dangling-symlink-into-root: a temporary parent containing the directory "app"

  Scenario: Refuse the reported dangling relative ancestor
    Given context-cache-refuse-dangling-symlink-into-root: these symbolic links
      | link | target      | style    |
      | link | app/missing | relative |
    When context-cache-refuse-dangling-symlink-into-root: Cache::at receives "link/kogen-context"
    Then context-cache-refuse-dangling-symlink-into-root: it returns None

  Scenario: Refuse an absolute dangling link as the cache directory
    Given context-cache-refuse-dangling-symlink-into-root: these symbolic links
      | link | target      | style    |
      | link | app/missing | absolute |
    When context-cache-refuse-dangling-symlink-into-root: Cache::at receives "link"
    Then context-cache-refuse-dangling-symlink-into-root: it returns None

  Scenario: Refuse a dangling chain into the root
    Given context-cache-refuse-dangling-symlink-into-root: these symbolic links
      | link           | target         | style    |
      | link           | aliases/second | absolute |
      | aliases/second | ../app/missing | relative |
    When context-cache-refuse-dangling-symlink-into-root: Cache::at receives "link/kogen-context"
    Then context-cache-refuse-dangling-symlink-into-root: it returns None

  Scenario: Accept the resolved outside destination of a dangling link
    Given context-cache-refuse-dangling-symlink-into-root: these symbolic links
      | link | target       | style    |
      | link | app2/missing | relative |
    When context-cache-refuse-dangling-symlink-into-root: Cache::at receives "link/kogen-context"
    Then context-cache-refuse-dangling-symlink-into-root: it returns Some with resolved directory "app2/missing/kogen-context"

  Scenario: Refuse a symbolic link loop and return
    Given context-cache-refuse-dangling-symlink-into-root: these symbolic links
      | link  | target | style    |
      | link  | other  | relative |
      | other | link   | relative |
    When context-cache-refuse-dangling-symlink-into-root: Cache::at receives "link/kogen-context"
    Then context-cache-refuse-dangling-symlink-into-root: it returns None

  Scenario: Keep refusing a destination equal to the root
    Given context-cache-refuse-dangling-symlink-into-root: these symbolic links
      | link | target | style    |
      | link | app    | relative |
    When context-cache-refuse-dangling-symlink-into-root: Cache::at receives "link"
    Then context-cache-refuse-dangling-symlink-into-root: it returns None
