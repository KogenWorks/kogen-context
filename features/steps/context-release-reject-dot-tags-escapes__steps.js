'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const prefix = 'context-release-reject-dot-tags-escapes: ';
const root = path.resolve(__dirname, '../..');

function shell(args, options) {
  const { error, status, stdout, stderr } = spawnSync('/bin/sh', args, { encoding: 'utf8', ...options });
  if (error) throw error;
  return { status, stdout, stderr };
}

function release(script, tag) {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'release-tag-'));
  try {
    const scripts = path.join(cwd, 'scripts');
    const bin = path.join(cwd, 'bin');
    const trace = path.join(cwd, 'git-arguments');
    fs.mkdirSync(scripts);
    fs.mkdirSync(bin);
    for (const file of [script, 'scripts/release-lib.sh']) {
      fs.copyFileSync(path.join(root, file), path.join(cwd, file));
    }
    fs.writeFileSync(trace, '');
    fs.writeFileSync(path.join(bin, 'git'), `#!/bin/sh
printf '%s\\n' "$@" >> "$TRACE"
case "$3:$4" in
  rev-parse:--show-toplevel) printf '%s\\n' "$PWD" ;;
  rev-parse:--verify) exit 1 ;;
  *) printf '%s\\n' 'unexpected fixture Git command' >&2; exit 2 ;;
esac
`, { mode: 0o755 });
    const env = { ...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH}`, TMPDIR: cwd, TRACE: trace };
    const result = shell([script, tag], { cwd, env });
    return { ...result, revParse: fs.readFileSync(trace, 'utf8').split('\n').includes('rev-parse') };
  } finally {
    fs.rmSync(cwd, { recursive: true, force: true });
  }
}

function observe(actual, line, revParse) {
  const expected = { status: 1, stdout: '', stderr: `${line}\n` };
  if (revParse !== undefined) expected.revParse = revParse;
  assert.deepEqual(actual, expected, `got ${JSON.stringify(actual)}, want ${JSON.stringify(expected)}`);
}

if (require.main !== module) {
  const { When, Then } = require('@cucumber/cucumber');
  When(prefix + 'I run {string} with tag {string} in a checkout with no tags', function (script, tag) {
    this.releaseTagResult = release(script, tag);
  });
  When(prefix + 'I source {string} as {string} and call fail with {string}', function (script, name, message) {
    this.releaseTagResult = shell(['-c', 'SCRIPT=$2; . "$1"; fail "$3"', 'sh', path.join(root, script), name, message]);
  });
  Then(prefix + 'it exits 1 with empty stdout and stderr line {string}, without Git rev-parse', function (line) {
    observe(this.releaseTagResult, line, false);
  });
  Then(prefix + 'it exits 1 with empty stdout and stderr line {string}, after Git rev-parse', function (line) {
    observe(this.releaseTagResult, line, true);
  });
  Then(prefix + 'it exits 1 with empty stdout and stderr line {string}', function (line) {
    observe(this.releaseTagResult, line);
  });
} else {
  const line = 'release.sh: tag name must match [A-Za-z0-9._-]+: bad\\ntag';
  const rejected = { status: 1, stdout: '', stderr: `${line}\n`, revParse: false };
  const absent = { status: 1, stdout: '', stderr: 'release.sh: no such tag: v0.1.0\n', revParse: true };
  const failed = { status: 1, stdout: '', stderr: 'release.sh: -n\n' };
  if (process.argv[2] === 'good') {
    observe(rejected, line, false);
    observe(absent, 'release.sh: no such tag: v0.1.0', true);
    observe(failed, 'release.sh: -n');
    console.log('accepted exact release diagnostics and Git behavior');
  } else {
    assert.equal(process.argv[2], 'bad');
    for (const mutation of [
      { status: 2 }, { stdout: 'unexpected\n' }, { stderr: rejected.stderr.replace('\\n', '\n') },
      { stderr: rejected.stderr.slice(0, -1) }, { revParse: true },
    ]) {
      assert.throws(() => observe({ ...rejected, ...mutation }, line, false), { code: 'ERR_ASSERTION' });
    }
    assert.throws(() => observe({ ...absent, revParse: false }, 'release.sh: no such tag: v0.1.0', true), { code: 'ERR_ASSERTION' });
    assert.throws(() => observe({ ...failed, stderr: 'release.sh: \n' }, 'release.sh: -n'), { code: 'ERR_ASSERTION' });
    console.log('rejected wrong status, output and Git behavior');
    process.exitCode = 23;
  }
}
