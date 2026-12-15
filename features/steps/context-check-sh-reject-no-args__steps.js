'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const prefix = 'context-check-sh-reject-no-args: ';

function observe(cwd, invocation) {
  const fixture = fs.mkdtempSync(path.join(os.tmpdir(), 'context-check-'));
  try {
    const tmp = path.join(fixture, 'tmp');
    const bin = path.join(fixture, 'bin');
    fs.mkdirSync(tmp);
    fs.mkdirSync(bin);
    fs.writeFileSync(path.join(bin, 'mktemp'), `#!/bin/sh
PATH=$CONTEXT_CHECK_ORIGINAL_PATH
export PATH
if [ "$#" -eq 1 ] && [ "$1" = -d ]; then
    set -- -d "$TMPDIR/check.XXXXXXXXXX"
fi
exec mktemp "$@"
`, { mode: 0o755 });
    const result = spawnSync('sh', ['-c', `exec ${invocation}`], {
      cwd,
      env: {
        ...process.env,
        TMPDIR: tmp,
        CONTEXT_CHECK_ORIGINAL_PATH: process.env.PATH,
        PATH: `${bin}${path.delimiter}${process.env.PATH}`,
      },
      encoding: 'utf8',
    });
    if (result.error) throw result.error;
    assert.equal(result.signal, null, `${invocation}: unexpected signal`);
    return {
      status: result.status,
      stdout: result.stdout,
      stderr: result.stderr,
      remaining: fs.readdirSync(tmp),
    };
  } finally {
    fs.rmSync(fixture, { recursive: true, force: true });
  }
}

function verify(invocation, actual, { status, stdout, stderr }) {
  assert.deepEqual(actual, { status: Number(status), stdout, stderr, remaining: [] }, invocation);
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'context-check-control-'));
  try {
    const script = [
      'work=$(mktemp -d) || exit 1',
      ...(mode === 'good' ? ['rmdir "$work" || exit 1'] : []),
      "printf 'check summary:\\nPASS true\\n'",
    ];
    fs.writeFileSync(path.join(cwd, 'control.sh'), script.join('\n') + '\n');
    const invocation = 'sh control.sh';
    const expected = { status: 0, stdout: 'check summary:\nPASS true\n', stderr: '' };
    const actual = observe(cwd, invocation);
    try {
      verify(invocation, actual, expected);
      console.log('observer accepted the result and cleanup');
    } catch (error) {
      if (mode !== 'bad' || error.code !== 'ERR_ASSERTION' || actual.remaining.length !== 1) throw error;
      verify(invocation, { ...actual, remaining: [] }, expected);
      console.log('observer rejected the leaked directory');
      process.exitCode = 1;
    }
  } finally {
    fs.rmSync(cwd, { recursive: true, force: true });
  }
} else {
  const { When, Then } = require('@cucumber/cucumber');
  const repo = path.resolve(__dirname, '..', '..');
  When(prefix + 'I run {string}', function (invocation) {
    this.contextCheckNoArgs = { invocation, actual: observe(repo, invocation) };
  });
  Then(prefix + 'the process has the following result and leaves no temporary directory', function (table) {
    const { invocation, actual } = this.contextCheckNoArgs;
    verify(invocation, actual, table.rowsHash());
  });
}
