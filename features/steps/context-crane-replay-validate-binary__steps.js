'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const prefix = 'context-crane-replay-validate-binary: ';
const script = path.resolve(__dirname, '../../scripts/crane-replay.sh');

function observe(actual, expected) {
  const got = Object.fromEntries(Object.keys(expected).map((key) => [key, actual[key]]));
  assert.deepEqual(got, expected, `got ${JSON.stringify(got)}, want ${JSON.stringify(expected)}`);
}

function refusal(status, stderr) {
  return { status, stderr: `${stderr}\n`, gitCalls: '' };
}

function invocation(status, binary, argument) {
  return { status, binaryCalls: [`${binary}\t1\t${argument}`] };
}

function executable(filename, body) {
  fs.writeFileSync(filename, `#!/bin/sh\n${body}\n`, { mode: 0o755 });
}

function hostTool(tool) {
  const found = spawnSync('/bin/sh', ['-c', 'command -v "$1"', 'sh', tool], { encoding: 'utf8' });
  if (found.error) throw found.error;
  assert.equal(found.status, 0, `command -v ${tool}: got ${found.status}, want 0`);
  return path.resolve(found.stdout.trim());
}

function caller(world, missing) {
  world.scratch = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'crane-replay-')));
  world.cwd = path.join(world.scratch, 'caller');
  const tools = path.join(world.scratch, 'tools');
  const tmp = path.join(world.scratch, 'tmp');
  for (const dir of [world.cwd, tools, tmp]) fs.mkdirSync(dir);
  world.env = {
    LC_ALL: 'C', PATH: tools, TMPDIR: tmp,
    REPLAY_GIT_LOG: path.join(world.scratch, 'git.log'),
    REPLAY_BINARY_LOG: path.join(world.scratch, 'binary.log'),
  };
  for (const tool of ['python3', 'mktemp', 'mkdir', 'rm', 'cat']) {
    if (tool !== missing) fs.symlinkSync(hostTool(tool), path.join(tools, tool));
  }
  if (missing !== 'tar') executable(path.join(tools, 'tar'), 'exit 0');
  if (missing !== 'git') executable(path.join(tools, 'git'), `
    printf 'GIT_CALLED %s\\n' "$*" >> "$REPLAY_GIT_LOG"
    if [ "$REPLAY_ALLOW_GIT" != yes ]; then
      printf 'GIT_CALLED %s\\n' "$*" >&2
      exit 1
    fi
    case "$1:$3" in
      init:*) mkdir "$3" ;;
      -C:fetch|-C:archive) exit 0 ;;
      -C:rev-parse) printf '%s\\n' "\${6%\\^*}" ;;
      *) exit 91 ;;
    esac`);
}

function readLog(filename) {
  try {
    return fs.readFileSync(filename, 'utf8');
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    return '';
  }
}

function run(world, binary) {
  world.resolved = path.resolve(world.cwd, binary);
  const result = spawnSync('/bin/sh', [script, binary], { cwd: world.cwd, env: world.env, encoding: 'utf8' });
  if (result.error) throw result.error;
  const calls = readLog(world.env.REPLAY_BINARY_LOG);
  world.result = {
    status: result.status, stderr: result.stderr,
    gitCalls: readLog(world.env.REPLAY_GIT_LOG),
    binaryCalls: calls === '' ? [] : [...new Set(calls.trimEnd().split('\n'))],
  };
}

if (require.main !== module) {
  const { After, Given, Then, When } = require('@cucumber/cucumber');

  After(function () {
    if (this.scratch) fs.rmSync(this.scratch, { recursive: true, force: true });
  });

  Given(prefix + 'a caller directory with all replay tools', function () {
    caller(this);
  });

  Given(prefix + 'a caller directory with every replay tool except {string}', function (tool) {
    caller(this, tool);
  });

  Given(prefix + 'the path {string} is absent', function (filename) {
    assert.throws(() => fs.lstatSync(filename), { code: 'ENOENT' }, `got a path other than absent; want ${filename} absent`);
  });

  Given(prefix + 'a non-executable regular file named {string} in that directory', function (name) {
    fs.writeFileSync(path.join(this.cwd, name), '', { mode: 0o644 });
  });

  Given(prefix + 'a directory named {string} in that directory', function (name) {
    fs.mkdirSync(path.join(this.cwd, name));
  });

  Given(prefix + 'an executable regular file named {string} in that directory', function (name) {
    this.env.REPLAY_ALLOW_GIT = 'yes';
    executable(path.join(this.cwd, name), `
      printf '%s\\t%s\\t%s\\n' "$0" "$#" "$1" >> "$REPLAY_BINARY_LOG"
      printf '%s\\n' '{"operation":"search","matches":[]}'`);
  });

  When(prefix + 'replay runs with the binary argument {string}', function (binary) {
    run(this, binary);
  });

  When(prefix + 'replay runs with the absolute path to {string}', function (binary) {
    run(this, path.join(this.cwd, binary));
  });

  Then(prefix + 'replay exits {int} with {string} on stderr and never invokes git', function (status, diagnostic) {
    observe(this.result, refusal(status, diagnostic.replace('<resolved-binary>', () => this.resolved)));
  });

  Then(prefix + 'replay exits {int} and invokes the file by its resolved absolute path with argument {string}', function (status, argument) {
    observe(this.result, invocation(status, this.resolved, argument));
  });
} else {
  const binary = '/caller/context binary';
  const diagnostic = 'crane-replay.sh: /caller/context binary is not an executable file';
  const refused = { status: 1, stderr: `${diagnostic}\n`, gitCalls: '', binaryCalls: [] };
  const invoked = { status: 0, stderr: '', gitCalls: 'GIT_CALLED init -q /tmp-work/repo\n', binaryCalls: ['/caller/context binary\t1\trequest'] };
  const expectedRefusal = refusal(1, diagnostic);
  const expectedInvocation = invocation(0, binary, 'request');
  if (process.argv[2] === 'good') {
    observe(refused, expectedRefusal);
    observe(invoked, expectedInvocation);
    console.log('observer accepted refusal and resolved invocation');
  } else {
    assert.equal(process.argv[2], 'bad');
    for (const [actual, expected] of [
      [{ ...refused, status: 0 }, expectedRefusal],
      [{ ...refused, stderr: '' }, expectedRefusal],
      [{ ...refused, gitCalls: invoked.gitCalls }, expectedRefusal],
      [{ ...invoked, binaryCalls: [] }, expectedInvocation],
      [{ ...invoked, binaryCalls: ['context binary\t1\trequest'] }, expectedInvocation],
    ]) assert.throws(() => observe(actual, expected), { code: 'ERR_ASSERTION' });
    console.log('observer rejected wrong status, stderr, Git activity, and invocation');
    process.exitCode = 23;
  }
}
