'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

function observe(args) {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'context-check-blank-'));
  try {
    const result = spawnSync('sh', args, { cwd, encoding: 'utf8' });
    if (result.error) throw result.error;
    assert.equal(result.signal, null, 'unexpected shell signal');
    return {
      status: String(result.status),
      stdout: result.stdout,
      stderr: result.stderr,
      marker: fs.readdirSync(cwd).includes('ran') ? 'present' : 'absent',
    };
  } finally {
    fs.rmSync(cwd, { recursive: true, force: true });
  }
}

function verify(actual, expected) {
  assert.deepEqual(actual, expected);
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const usage = "printf 'usage: scripts/check.sh COMMAND...\\n' >&2; exit 2";
  const actual = observe(['-c', mode === 'bad' ? `: > ran; ${usage}` : usage]);
  const expected = { status: '2', stdout: '', stderr: 'usage: scripts/check.sh COMMAND...\n', marker: 'absent' };
  try {
    verify(actual, expected);
    console.log('accepted refusal without side effect');
  } catch (error) {
    if (mode !== 'bad' || error.code !== 'ERR_ASSERTION' || actual.marker !== 'present') throw error;
    verify({ ...actual, marker: 'absent' }, expected);
    console.log('rejected refusal with side effect');
    process.exitCode = 1;
  }
} else {
  const { When, Then } = require('@cucumber/cucumber');
  const prefix = 'context-check-sh-reject-tab-only-command: ';
  const script = path.resolve(__dirname, '..', '..', 'scripts', 'check.sh');
  const blanks = { tab: '\t', newline: '\n', 'spaces-and-tabs': ' \t ' };

  When(prefix + 'I run the check script with {string} then {word} as arguments', function (command, blank) {
    assert.ok(Object.hasOwn(blanks, blank), `unknown blank argument: ${blank}`);
    this.blankCheckResult = observe([script, command, blanks[blank]]);
  });

  When(prefix + 'I run the check script with {string} as its only argument', function (command) {
    this.blankCheckResult = observe([script, command]);
  });

  Then(prefix + 'the invocation has this exact result', function (table) {
    verify(this.blankCheckResult, table.rowsHash());
  });
}
