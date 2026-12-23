'use strict';

// Steps of the Intent step-hooks-stay-in-their-own-scenarios. They run the
// project's acceptance command on the features of earlier Intents.

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

function expectPassed(run, summary) {
  assert.equal(run.status, 0, `got exit ${run.status}, want 0:\n${run.output}`);
  assert.ok(run.output.split('\n').includes(summary), `want the summary ${summary}, got:\n${run.output}`);
}

function expectNoEntry(entries, prefix) {
  const left = entries.filter((name) => name.startsWith(prefix));
  assert.deepEqual(left, [], `got left-over entries ${left.join(', ')}, want none`);
}

function expectNoMessage(run, count, message) {
  assert.ok(run.output.includes(`\n${count} scenarios (`), `want ${count} scenarios run, got exit ${run.status}:\n${run.output}`);
  assert.ok(!run.output.includes(message), `want no failure with ${message}, got:\n${run.output}`);
}

// Qualify the observers on the summaries that cucumber printed for these runs.
if (require.main === module) {
  const message = 'this.restore is not iterable';
  const passed = { status: 0, output: '\n40 hooks (40 passed)\n11 scenarios (11 passed)\n815 steps (815 passed)\n' };
  const failed = { status: 1, output: `\n           TypeError: ${message}\n\n40 hooks (40 passed)\n11 scenarios (3 passed, 8 failed)\n815 steps (807 passed, 8 failed)\n` };
  const older = { status: 1, output: '\n40 hooks (40 passed)\n32 scenarios (26 passed, 6 failed)\n2305 steps (2299 passed, 6 failed)\n' };
  if (process.argv[2] === 'good') {
    expectPassed(passed, '11 scenarios (11 passed)');
    expectNoEntry(['kogen-context-a'], 'kogen-search-');
    expectNoMessage(older, 32, message);
    console.log('observers accepted the valid runs');
  } else if (process.argv[2] === 'bad') {
    const refused = { name: 'AssertionError' };
    assert.throws(() => expectPassed(failed, '11 scenarios (11 passed)'), refused);
    assert.throws(() => expectPassed({ status: 0, output: '\n0 scenarios\n0 steps\n' }, '11 scenarios (11 passed)'), refused);
    assert.throws(() => expectNoEntry(['kogen-search-a'], 'kogen-search-'), refused);
    assert.throws(() => expectNoMessage({ ...older, output: `\nTypeError: ${message}${older.output}` }, 32, message), refused);
    assert.throws(() => expectNoMessage({ status: 0, output: '\n0 scenarios\n0 steps\n' }, 32, message), refused);
    console.log('observers rejected the invalid runs');
    process.exitCode = 1;
  } else {
    throw new Error('expected observer control good or bad');
  }
} else {
  const { After, Then, When } = require('@cucumber/cucumber');
  const p = 'step-hooks-stay-in-their-own-scenarios: ';
  const repo = path.resolve(__dirname, '..', '..');

  After(function () {
    if (!this.acceptanceRun) return;
    const { temporary } = this.acceptanceRun;
    // A run whose cleanup failed can leave directories without permissions.
    spawnSync('chmod', ['-R', 'u+rwX', temporary]);
    fs.rmSync(temporary, { recursive: true, force: true });
  });

  When(p + 'the acceptance command runs on the features of these Intents', { timeout: 115000 }, function (table) {
    const { KOGEN_CUCUMBER: modules, KOGEN_NODE: node } = process.env;
    assert.ok(modules && node, 'KOGEN_CUCUMBER and KOGEN_NODE must be set, as for the acceptance command');
    const temporary = fs.mkdtempSync(path.join(os.tmpdir(), 'kogen-hooks-'));
    this.acceptanceRun = { temporary };
    const features = table.hashes().map(({ intent }) => `.kogen/intents/${intent}/acceptance.feature`);
    const result = spawnSync(node, [
      path.join(modules, '@cucumber/cucumber/bin/cucumber.js'),
      '--strict', '--require', 'features/steps/*.js', ...features,
    ], {
      cwd: repo,
      encoding: 'utf8',
      env: { ...process.env, NODE_PATH: modules, TMPDIR: temporary },
      maxBuffer: 64 * 1024 * 1024,
      timeout: 110000,
    });
    assert.ifError(result.error);
    this.acceptanceRun.status = result.status;
    this.acceptanceRun.output = result.stdout + result.stderr;
  });

  Then(p + 'the run ends with exit 0 and the summary {string}', function (summary) {
    expectPassed(this.acceptanceRun, summary);
  });

  Then(p + 'the temporary folder holds no entry whose name starts with {string}', function (prefix) {
    expectNoEntry(fs.readdirSync(this.acceptanceRun.temporary), prefix);
  });

  Then(p + 'the run executes {int} scenarios and none fails with the message {string}', function (count, message) {
    expectNoMessage(this.acceptanceRun, count, message);
  });
}
