Feature: CLI commands and version 1 JSON request contract

  Scenario: Development build prints its version line
    When I run kogen-context with arguments "version"
    Then the command exits with status 0
    And stdout equals the current package development version line
    And stderr is empty

  Scenario: Help lists every supported command
    When I run kogen-context with arguments "--help"
    Then the command exits with status 0
    And stdout contains "kogen-context search ROOT LITERAL"
    And stdout contains "kogen-context read ROOT PATH START END"
    And stdout contains "kogen-context request"
    And stdout contains "kogen-context version"
    And stderr is empty

  Scenario: Usage refusals exit 2 and report JSON errors on stderr
    When I run kogen-context with arguments "bogus"
    Then the command exits with status 2
    And stdout is empty
    And stderr error code is "usage"
    And stderr error message contains "bogus"
    When I run kogen-context with arguments "search only-root"
    Then the command exits with status 2
    And stdout is empty
    And stderr error code is "usage"
    And stderr error message contains "search expects 2 arguments"
    When I run kogen-context with arguments "read only-root"
    Then the command exits with status 2
    And stdout is empty
    And stderr error code is "usage"
    And stderr error message contains "read expects 4 arguments"
    When I run kogen-context with arguments "version extra"
    Then the command exits with status 2
    And stdout is empty
    And stderr error code is "usage"
    When I run kogen-context with arguments "request extra"
    Then the command exits with status 2
    And stdout is empty
    And stderr error code is "usage"

  Scenario: Malformed or non-object request returns invalid_request with empty stderr
    When I send request input "not json"
    Then the command exits with status 2
    And stderr is empty
    And the packet version is 1
    And the packet error code is "invalid_request"
    And the packet error message equals "request is not one valid JSON object"
    When I send request input "[]"
    Then the command exits with status 2
    And stderr is empty
    And the packet error code is "invalid_request"
    And the packet error message equals "request is not one valid JSON object"

  Scenario: Unsupported version takes precedence over schema errors
    When I send request input '{"version":2,"operation":"unknown"}'
    Then the command exits with status 2
    And stderr is empty
    And the packet version is 1
    And the packet error code is "unsupported_version"
    And the packet error message equals "request version must be 1"
    When I send request input '{"version":"1","root":"r","operation":"search","literal":"x"}'
    Then the command exits with status 2
    And stderr is empty
    And the packet error code is "unsupported_version"

  Scenario: Schema refusals name the first offending field without echoing request values
    When I send request input '{"version":1,"root":"secret-root-value","operation":"find","literal":"x"}'
    Then the command exits with status 2
    And stderr is empty
    And the packet error code is "invalid_request"
    And the packet error message contains "operation"
    And the packet error message contains "find"
    And the packet error message does not contain "secret-root-value"
    When I send request input '{"version":1,"root":"secret-root-value","operation":"search","literal":"x","limits":{"max_matches":101}}'
    Then the command exits with status 2
    And stderr is empty
    And the packet error code is "invalid_request"
    And the packet error message contains "max_matches"
    And the packet error message contains "100"
    And the packet error message does not contain "secret-root-value"
    When I send request input '{"version":1,"root":"secret-root-value","operation":"search","literal":"x","order":"bogus"}'
    Then the command exits with status 2
    And stderr is empty
    And the packet error code is "invalid_request"
    And the packet error message contains "order"
    And the packet error message does not contain "secret-root-value"

  Scenario: Request input larger than 1 MiB is refused without echoing bytes
    When I send an oversized request with sentinel "oversized-sentinel-9a4e"
    Then the command exits with status 2
    And stderr is empty
    And the packet version is 1
    And the packet error code is "invalid_request"
    And stdout does not contain "oversized-sentinel-9a4e"
