'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const prefix = 'context-crane-bench-preserve-diagnostic-escapes: ';
const script = path.resolve(__dirname, '../../scripts/crane-bench.sh');
const tools = ['git', 'rg', 'tar', 'python3'];

function caller(world, missing) {
  world.craneBenchRoot = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'crane-bench-')));
  world.cwd = path.join(world.craneBenchRoot, 'caller');
  world.env = {
    PATH: path.join(world.craneBenchRoot, 'tools'),
    HOME: path.join(world.craneBenchRoot, 'home'),
    TMPDIR: path.join(world.craneBenchRoot, 'tmp'),
    LC_ALL: 'C',
  };
  const git = 'case "$1:$3" in\n  clone:*|fetch:*|-C:clone|-C:fetch) printf "%s\\n" "$*" >> "$TMPDIR/git-transfers" ;;\nesac';
  for (const dir of [world.cwd, world.env.PATH, world.env.HOME, world.env.TMPDIR]) fs.mkdirSync(dir);
  for (const tool of tools.filter((name) => name !== missing)) {
    fs.writeFileSync(path.join(world.env.PATH, tool), `#!/bin/sh\n${tool === 'git' ? git : ':'}\n`, { mode: 0o755 });
  }
}

function snapshot(dir, excluded) {
  return fs.readdirSync(dir).sort().filter((name) => path.join(dir, name) !== excluded).map((name) => {
    const file = path.join(dir, name);
    const stat = fs.lstatSync(file);
    if (stat.isDirectory()) return [name, stat.mode, snapshot(file, excluded)];
    if (stat.isSymbolicLink()) return [name, stat.mode, fs.readlinkSync(file)];
    return [name, stat.mode, stat.isFile() ? fs.readFileSync(file).toString('hex') : null];
  });
}

function run(world, binary, entry = script) {
  world.before = snapshot(world.craneBenchRoot, world.env.TMPDIR);
  world.result = spawnSync('/bin/sh', [entry, binary], { cwd: world.cwd, env: world.env });
  if (world.result.error) throw world.result.error;
}

function refusal(world, status, line) {
  const got = world.result;
  const want = Buffer.from(`${line.replace('<cwd>', () => world.cwd)}\n`);
  assert.equal(got.status, status, `status got ${got.status}, want ${status}; stderr: ${JSON.stringify(got.stderr.toString())}`);
  assert.deepEqual(got.stderr, want, `stderr got ${JSON.stringify(got.stderr.toString())}, want ${JSON.stringify(want.toString())}`);
}

function noSideEffects(world) {
  const transfers = fs.readdirSync(world.env.TMPDIR).filter((name) => name === 'git-transfers');
  assert.deepEqual(transfers, [], 'got a Git clone or fetch attempt, want none');
  const got = snapshot(world.craneBenchRoot, world.env.TMPDIR);
  assert.deepEqual(got, world.before, 'files outside TMPDIR: got an altered caller, home or tool fixture, want it unchanged');
}

function clean(world) {
  if (world.craneBenchRoot) fs.rmSync(world.craneBenchRoot, { recursive: true, force: true });
}

if (require.main !== module) {
  const { After, Given, When, Then } = require('@cucumber/cucumber');
  After(function () { clean(this); });
  Given(prefix + 'a temporary caller with all benchmark tools on PATH', function () { caller(this); });
  Given(prefix + 'a temporary caller with every benchmark tool except {string} on PATH', function (tool) { caller(this, tool); });
  Given(prefix + 'a non-executable file named {string} in the caller directory', function (name) {
    fs.writeFileSync(path.join(this.cwd, name), '', { mode: 0o644 });
  });
  Given(prefix + 'an executable file named {string} in the caller directory', function (name) {
    fs.writeFileSync(path.join(this.cwd, name), '#!/bin/sh\nexit 0\n', { mode: 0o755 });
  });
  When(prefix + String.raw`the caller runs sh scripts\/crane-bench.sh {string}`, function (binary) { run(this, binary); });
  Then(prefix + 'it exits {int} with exactly this line on stderr', function (status, line) { refusal(this, status, line); });
  Then(prefix + 'it neither fetches Crane nor writes outside its temporary directory', function () { noSideEffects(this); });
} else {
  const line = 'crane-bench.sh: <cwd>/missing\\name is not an executable file';
  const message = 'printf "%s\\n" "crane-bench.sh: $PWD/$1 is not an executable file" >&2';
  function exercise(body, check, expectedFailure) {
    const world = {};
    try {
      caller(world, 'rg');
      const fixture = path.join(world.craneBenchRoot, 'fixture.sh');
      fs.writeFileSync(fixture, body);
      run(world, 'missing\\name', fixture);
      if (expectedFailure) assert.throws(() => check(world), expectedFailure);
      else check(world);
    } finally {
      clean(world);
    }
  }
  if (process.argv[2] === 'good') {
    exercise(`${message}\nexit 1`, (world) => { refusal(world, 1, line); noSideEffects(world); });
    console.log('accepted exact refusal and unchanged fixture');
  } else {
    assert.equal(process.argv[2], 'bad');
    exercise(`${message}\nexit 2`, (world) => refusal(world, 1, line), /status got 2, want 1/);
    exercise(`${message}\nprintf '\\n' >&2\nexit 1`, (world) => refusal(world, 1, line), /stderr got/);
    for (const [effect, failure] of [
      ['git -C "$TMPDIR" fetch example', /got a Git clone or fetch attempt/],
      [': > outside', /got an altered caller, home or tool fixture/],
    ]) {
      exercise(`${effect}\n${message}\nexit 1`, (world) => { refusal(world, 1, line); noSideEffects(world); }, failure);
    }
    console.log('rejected wrong status, stderr, Git transfer and outside write');
    process.exitCode = 23;
  }
}
