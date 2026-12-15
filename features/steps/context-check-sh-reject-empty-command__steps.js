'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

function observe(args) {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'context-empty-command-'));
  try {
    const result = spawnSync('sh', args, { cwd, encoding: 'utf8' });
    if (result.error) throw result.error;
    assert.equal(result.signal, null, 'unexpected shell signal');
    return {
      status: String(result.status),
      stdout: result.stdout,
      stderr: result.stderr,
      ran: fs.readdirSync(cwd).includes('ran') ? 'present' : 'absent',
    };
  } finally {
    fs.rmSync(cwd, { recursive: true, force: true });
  }
}

function verify(actual, expected) {
  const { ran, ...result } = actual;
  assert.deepEqual(Object.hasOwn(expected, 'ran') ? { ...result, ran } : result, expected);
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const usage = "printf 'usage: scripts/check.sh COMMAND...\\n' >&2; exit 2";
  const actual = observe(['-c', mode === 'bad' ? `touch ran && ${usage}` : usage]);
  const expected = { status: '2', stdout: '', stderr: 'usage: scripts/check.sh COMMAND...\n', ran: 'absent' };
  try {
    verify(actual, expected);
    console.log('accepted usage without ran');
  } catch (error) {
    if (mode !== 'bad' || error.code !== 'ERR_ASSERTION' || actual.ran !== 'present') throw error;
    verify({ ...actual, ran: 'absent' }, expected);
    console.log('rejected usage with ran');
    process.exitCode = 1;
  }
} else {
  const { When, Then } = require('@cucumber/cucumber');
  const prefix = 'context-check-sh-reject-empty-command: ';
  const script = path.resolve(__dirname, '..', '..', 'scripts', 'check.sh');
  const entry = 'sh scripts/check.sh';

  When(prefix + 'I run {string} in an empty directory', function (invocation) {
    assert.ok(invocation === entry || invocation.startsWith(entry + ' '), invocation);
    const operands = invocation.slice(entry.length);
    this.contextEmptyCommand = observe(['-c', `exec sh "$1"${operands}`, 'check-acceptance', script]);
  });

  Then(prefix + 'the invocation has this exact result', function (table) {
    verify(this.contextEmptyCommand, table.rowsHash());
  });
}
