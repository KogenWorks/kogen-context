'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const prefix = 'context-release-lib-fail-missing-sha256: ';
const root = path.resolve(__dirname, '../..');
const library = path.join(root, 'scripts/release-lib.sh');

function shell(args, options) {
  const result = spawnSync('/bin/sh', args, { encoding: 'utf8', ...options });
  if (result.error) throw result.error;
  assert.equal(result.signal, null, `got signal ${result.signal}, want normal exit`);
  return result;
}

function isolated(world, tools) {
  world.scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'release-sha256-'));
  const bin = path.join(world.scratch, 'bin');
  fs.mkdirSync(bin);
  world.env = { PATH: bin, TMPDIR: world.scratch, LC_ALL: 'C' };
  for (const tool of tools) {
    const found = shell(['-c', 'command -v "$1"', 'sh', tool]);
    assert.equal(found.status, 0, `command -v ${tool}: got ${found.status}, want 0`);
    fs.symlinkSync(found.stdout.trim(), path.join(bin, tool));
  }
}

function executable(filename, body) {
  fs.writeFileSync(filename, `#!/bin/sh\n${body}\n`, { mode: 0o755 });
}

function prepareRelease(world) {
  isolated(world, ['cat', 'chmod', 'cmp', 'cut', 'dirname', 'mkdir', 'mktemp', 'rm', 'sed', 'tar', 'tr']);
  const bin = world.env.PATH;
  fs.mkdirSync(path.join(world.scratch, 'source'));
  executable(path.join(bin, 'git'), `
    case "$3" in
      rev-parse)
        case "$4" in
          --show-toplevel) printf '%s\\n' "$TMPDIR/source" ;;
          --verify) printf '%s\\n' fixture ;;
          *) exit 91 ;;
        esac ;;
      archive) exec tar -cf "$6" -C "$TMPDIR/source" . ;;
      *) exit 91 ;;
    esac`);
  executable(path.join(bin, 'rustc'), "printf '%s\\n' 'host: x86_64-unknown-linux-gnu'");
  executable(path.join(bin, 'cargo'), `
    case "$1" in
      build)
        mkdir -p "$CARGO_TARGET_DIR/release" || exit 92
        binary="$CARGO_TARGET_DIR/release/kogen-context"
        cat > "$binary" <<'BINARY' || exit 93
#!/bin/sh
[ "$1" = version ] || exit 94
printf '%s\\n' 'kogen-context fixture (development build)'
BINARY
        chmod +x "$binary" ;;
      test) [ -x "$KOGEN_CONTEXT_BIN" ] ;;
      *) exit 95 ;;
    esac`);
  executable(path.join(bin, 'sha256sum'), `
    printf '%s\\n' 'fixture hasher: checksum failed' >&2
    exit 97`);
}

function observe({ status, stdout, stderr }, { exit, output, diagnostic }) {
  const problems = [];
  if (exit === 'nonzero' ? !(Number.isInteger(status) && status !== 0) : status !== exit) {
    problems.push(`status got ${status}, want ${exit}`);
  }
  if (stdout !== output) problems.push(`stdout got ${JSON.stringify(stdout)}, want ${JSON.stringify(output)}`);
  if (diagnostic && !diagnostic.test(stderr)) {
    problems.push(`stderr got ${JSON.stringify(stderr)}, want ${diagnostic}`);
  }
  assert.equal(problems.join('\n'), '');
}

const hashFailure = { exit: 'nonzero', output: '' };
const noTools = { ...hashFailure, diagnostic: /\S/ };
const digestSuccess = (digest) => ({ exit: 0, output: `${digest}\n` });
const releaseFailure = {
  exit: 1,
  output: '',
  diagnostic: /(?:^|\n)fixture hasher: checksum failed\n[\s\S]*?^release-check\.sh: \S/m,
};

if (require.main !== module) {
  const { After, Given, Then, When } = require('@cucumber/cucumber');

  After(function () {
    if (this.scratch) fs.rmSync(this.scratch, { recursive: true, force: true });
  });

  Given(prefix + 'an isolated PATH with only {string} as its hash tool', function (tool) {
    isolated(this, ['cut', 'tr', tool]);
  });
  Given(prefix + 'an isolated PATH with cut and tr but no hash tool', function () {
    isolated(this, ['cut', 'tr']);
  });
  Given(prefix + 'the regular file {string} contains exactly {string}', function (name, bytes) {
    fs.writeFileSync(path.join(this.scratch, name), bytes);
  });
  Given(prefix + 'the regular file {string} is unreadable', function (name) {
    const file = path.join(this.scratch, name);
    fs.writeFileSync(file, 'abc', { mode: 0o000 });
    assert.throws(() => fs.readFileSync(file), { code: 'EACCES' }, 'the acceptance runner must be unable to read the fixture');
  });
  When(prefix + 'sha256_of hashes {string}', function (argument) {
    const file = argument === 'digest input' ? path.join(this.scratch, argument) : argument;
    this.result = shell(['-c', '. "$1"; sha256_of "$2"', 'sh', library, file], { cwd: root, env: this.env });
  });
  Then(prefix + 'hashing fails with empty stdout', function () {
    observe(this.result, hashFailure);
  });
  Then(prefix + 'hashing fails with empty stdout and an error on stderr', function () {
    observe(this.result, noTools);
  });
  Then(prefix + 'hashing succeeds with digest {string}', function (digest) {
    observe(this.result, digestSuccess(digest));
  });
  Given(prefix + 'a release-check run whose only hash tool refuses the built binary', function () {
    prepareRelease(this);
  });
  When(prefix + 'scripts\\/release-check.sh runs', function () {
    this.result = shell([path.join(root, 'scripts/release-check.sh')], { cwd: root, env: this.env });
  });
  Then(prefix + 'the release fails through fail without printing a success line', function () {
    observe(this.result, releaseFailure);
  });
} else {
  const failed = { status: 2, stdout: '', stderr: 'no hash tool found\n' };
  const stopped = { status: 1, stdout: '', stderr: 'fixture hasher: checksum failed\nrelease-check.sh: cannot hash binary\n' };
  const digest = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
  const hashed = { status: 0, stdout: `${digest}\n`, stderr: '' };
  if (process.argv[2] === 'good') {
    observe(failed, hashFailure);
    observe(failed, noTools);
    observe(hashed, digestSuccess(digest));
    observe(stopped, releaseFailure);
    console.log('accepted hash and pipeline outcomes');
  } else {
    assert.equal(process.argv[2], 'bad');
    for (const [result, expectation] of [
      [{ ...failed, status: 0 }, hashFailure],
      [{ ...failed, stdout: hashed.stdout }, hashFailure],
      [{ ...failed, stderr: '' }, noTools],
      [{ ...hashed, stdout: `${digest.toUpperCase()}\n` }, digestSuccess(digest)],
      [{ ...stopped, status: 0 }, releaseFailure],
      [{ ...stopped, stdout: 'release check passed: linux-x86_64 \n' }, releaseFailure],
      [{ ...stopped, stderr: 'fixture hasher: checksum failed\n' }, releaseFailure],
      [{ ...stopped, stderr: 'release-check.sh: cannot hash binary\n' }, releaseFailure],
    ]) assert.throws(() => observe(result, expectation), { code: 'ERR_ASSERTION' });
    console.log('rejected wrong hash and pipeline outcomes');
    process.exitCode = 23;
  }
}
