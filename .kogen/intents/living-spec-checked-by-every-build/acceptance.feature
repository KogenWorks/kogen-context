Feature: Living behavioral specification checked on every Build
  This feature verifies that the repository provides a zero-dependency living specification under spec/ and registers it as the spec check in .kogen/project.yaml.

  Scenario: Project configuration registers the spec check and README documents it
    When living-spec-checked-by-every-build: the project configuration and living spec README are read
    Then living-spec-checked-by-every-build: the project configuration inserts the spec check directly after the build check
    And living-spec-checked-by-every-build: the living spec README explains why the check runs no separate Quint model

  Scenario: Living spec script is executable, runs offline, and passes all 25 scenarios
    When living-spec-checked-by-every-build: the living spec script is checked and executed offline
    Then living-spec-checked-by-every-build: the spec check script is executable and passes all 25 scenarios
    And living-spec-checked-by-every-build: the living spec contains the expected prose, feature, and runner files

  Scenario: Living spec runner fails on parse errors, missing Then, and unbound steps
    When living-spec-checked-by-every-build: the living spec runner is tested against invalid feature files
    Then living-spec-checked-by-every-build: every invalid feature mutation fails with a non-zero exit status
