# Limit a cleanup hook to its own scenarios

Slug: step-hooks-stay-in-their-own-scenarios
Model: not applicable — one condition of a test cleanup hook changes; no state or transition is added
Acceptance:
- .kogen/intents/step-hooks-stay-in-their-own-scenarios/acceptance.feature
- features/steps/step-hooks-stay-in-their-own-scenarios__steps.js

The acceptance command loads every step file, so the untagged cleanup hook of the Intent search-reports-directory-traversal-errors runs after every scenario of every Intent. It returns early only without a checkout folder in the scenario's world. Any other Intent that stores its own folder under the same name fails with `this.restore is not iterable`.

The hook now returns early unless `this.restore` exists, which only the first step of its own Intent sets. This condition replaces the check of `this.root`. The step file is protected, so this package carries its complete new content, the same as today except for that condition. The replacement is the whole implementation.

All Rust code, every existing feature file and every other existing step file stay unchanged. Some scenarios of earlier Intents also expect older messages or an older schema. They keep failing for that reason once the hook no longer hides it, and this change does not touch them.

## Decisions
- The cleanup hook acts only on scenarios that its own Intent's steps started: it returns early unless `this.restore` exists. For every other scenario the hook does nothing. (evidence: features/steps/search-reports-directory-traversal-errors__steps.js) (source: request)
- For its own scenarios nothing changes: file modes are restored and the checkout is removed as before. (evidence: features/steps/search-reports-directory-traversal-errors__steps.js) (source: request)
- The new scenarios run the project's acceptance command on the earlier features, because no configured check runs them. (evidence: .kogen/project.yaml) (source: request)

## Source comparison
- Addressed: the combined run of three Intents with exit 0 and 11 passed scenarios, and the temporary folder without `kogen-search-` entries, are the first scenario.
- Addressed: the bounded-read run without the message `this.restore is not iterable` is the second scenario. It accepts a run that ends with exit 1, because the older expectations are out of scope.
- Addressed: the request names no earlier expectation made false. No feature file expects the hook to act on another Intent's scenarios, so only the one step file is replaced.

## Proof size
The new step file starts the acceptance command as a child process. No existing step runs the features of other Intents, and the defect appears only when scenarios of several Intents run with every step file loaded.

## Tests
- The hook does nothing after a scenario of another Intent: run the earlier Intents with the acceptance command (regression)
- The hook still restores file modes and removes the checkouts of its own scenarios: look for left-over checkouts after the combined run (scenario)

## Feasibility
- In a scratch copy on Linux, the combined run gave 3 passed and 8 failed scenarios with the current hook, and 11 passed with the new condition. Both new scenarios failed with the current hook and passed with the new condition, in about 11 s. A hook that skips its own scenarios with changed modes was rejected by the check for left-over checkouts.
- evidence: {"id":"nested-run-observer","kind":"observer","inputs":[],"observers":["features/steps/step-hooks-stay-in-their-own-scenarios__steps.js"],"checks":[{"name":"good","command":"node features/steps/step-hooks-stay-in-their-own-scenarios__steps.js good","exit":0,"output":"observers accepted the valid runs\n"},{"name":"bad","command":"node features/steps/step-hooks-stay-in-their-own-scenarios__steps.js bad","exit":1,"output":"observers rejected the invalid runs\n"}]}
