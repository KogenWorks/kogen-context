'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

function observeStatus(result, status) {
  assert.equal(result.status, status, `exit status: got ${result.status}, want ${status}\n${result.stdout}${result.stderr}`);
}

function observeStdout(stdout, prefix) {
  assert.ok(stdout.startsWith(`${prefix} `), `stdout: got ${JSON.stringify(stdout)}, want a line beginning with ${JSON.stringify(prefix)}`);
}

function observeTemp(root, rel, record) {
  const created = record.trimEnd().split('\n');
  const parent = path.join(root, rel);
  assert.equal(created.length, 1, 'want one newly created temporary directory');
  assert.equal(path.dirname(path.resolve(root, created[0])), parent, `want a temporary directory inside ${rel}`);
  assert.deepEqual(fs.readdirSync(parent), [], `want ${rel} empty after exit`);
}

function observeArtifacts(root, rel, tag, manifest, platform) {
  const dir = path.join(root, rel);
  const name = `kogen-context-${tag}-${platform}`;
  const bin = path.join(dir, name);
  assert.deepEqual(fs.readdirSync(dir).sort(), [manifest, name].sort(), `want the binary and ${manifest} in ${rel}`);
  const info = fs.lstatSync(bin);
  assert.ok(info.isFile() && (info.mode & 0o100), `want an executable regular file at ${bin}`);
  const digest = createHash('sha256').update(fs.readFileSync(bin)).digest('hex');
  assert.equal(fs.readFileSync(path.join(dir, manifest), 'utf8'), `${digest}  ${name}\n`, `want the binary's SHA-256 and filename in ${manifest}`);
}

if (require.main === module) {
  const mode = process.argv[2];
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'release-relative-observer-'));
  try {
    const rel = 'reltmp';
    const tag = 'relative-tmpdir';
    const out = `target/kogen-context-release/${tag}`;
    const dir = path.join(root, out);
    const manifest = 'SHA256SUMS';
    const platform = 'linux-x86_64';
    const bin = `kogen-context-${tag}-${platform}`;
    const sums = path.join(dir, manifest);
    const record = 'reltmp/kogen-context-release.fixture\n';
    fs.mkdirSync(path.join(root, rel));
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, bin), 'abc', { mode: 0o755 });
    const line = `ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  ${bin}\n`;
    fs.writeFileSync(sums, line);
    const artifacts = () => observeArtifacts(root, out, tag, manifest, platform);
    if (mode === 'good') {
      observeStatus({ status: 0 }, 0);
      observeStdout(`release check passed: ${platform} ${line.split(' ')[0]}\n`, 'release check passed:');
      observeTemp(root, rel, record);
      artifacts();
      console.log('accepted status, stdout, cleanup and release artifacts');
    } else {
      assert.equal(mode, 'bad');
      const rejects = (fn) => assert.throws(fn, { code: 'ERR_ASSERTION' });
      rejects(() => observeStatus({ status: 1 }, 0));
      rejects(() => observeStdout('', 'release check passed:'));
      rejects(() => observeTemp(root, rel, 'kogen-context-release.fixture\n'));
      fs.mkdirSync(path.join(root, record.trimEnd()));
      rejects(() => observeTemp(root, rel, record));
      fs.writeFileSync(sums, line.replace(/^b/, 'a'));
      rejects(artifacts);
      fs.writeFileSync(sums, line);
      fs.chmodSync(path.join(dir, bin), 0o644);
      rejects(artifacts);
      fs.rmSync(path.join(dir, bin));
      rejects(artifacts);
      console.log('rejected bad status, stdout, cleanup and release artifacts');
      process.exitCode = 23;
    }
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
} else {
  const { After, Given, Then, When } = require('@cucumber/cucumber');
  const P = 'context-release-lib-relative-tmpdir: ';
  const repo = path.resolve(__dirname, '../..');
  const options = { timeout: 120000 };

  function run(command, args, cwd, env, input) {
    const result = spawnSync(command, args, { cwd, env, input, encoding: 'utf8' });
    if (result.error) throw result.error;
    return result;
  }

  function checked(command, args, cwd, env, input) {
    const result = run(command, args, cwd, env, input);
    assert.equal(result.status, 0, `${command} ${args.join(' ')} failed: ${result.stdout}${result.stderr}`);
    return result.stdout.trim();
  }

  After(function () {
    if (this.releaseRelative) fs.rmSync(this.releaseRelative.temp, { recursive: true, force: true });
  });

  Given(P + 'an isolated committed checkout with an existing empty directory {string}', options, function (rel) {
    const temp = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'release-relative-')));
    const root = path.join(temp, 'checkout');
    const record = path.join(temp, 'mktemp.log');
    const env = { ...process.env };
    for (const key of Object.keys(env)) {
      if (key.startsWith('GIT_') || key.startsWith('KOGEN_CONTEXT_')) delete env[key];
    }
    Object.assign(env, {
      GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_NOSYSTEM: '1',
      GIT_AUTHOR_NAME: 'Fixture', GIT_AUTHOR_EMAIL: 'fixture@example.invalid',
      GIT_COMMITTER_NAME: 'Fixture', GIT_COMMITTER_EMAIL: 'fixture@example.invalid',
      GIT_AUTHOR_DATE: '2026-01-01T00:00:00Z', GIT_COMMITTER_DATE: '2026-01-01T00:00:00Z',
    });
    this.releaseRelative = { temp, root, record, env };
    fs.mkdirSync(path.join(root, 'scripts'), { recursive: true });
    fs.mkdirSync(path.join(root, 'src'));
    fs.mkdirSync(path.join(root, 'tests'));
    fs.copyFileSync(path.join(repo, 'rust-toolchain.toml'), path.join(root, 'rust-toolchain.toml'));
    fs.writeFileSync(path.join(root, 'Cargo.toml'), `[package]
name = "kogen-context"
version = "0.1.0"
edition = "2024"
`);
    fs.writeFileSync(path.join(root, 'src/main.rs'), `fn main() {
    assert_eq!(std::env::args().nth(1).as_deref(), Some("version"));
    match (option_env!("KOGEN_CONTEXT_RELEASE_TAG"), option_env!("KOGEN_CONTEXT_RELEASE_COMMIT")) {
        (Some(tag), Some(commit)) => println!("kogen-context 0.1.0 (tag {tag}, commit {commit})"),
        (None, None) => println!("kogen-context 0.1.0 (development build)"),
        _ => panic!("incomplete version metadata"),
    }
}
`);
    fs.writeFileSync(path.join(root, 'tests/corpus.rs'), `#[test]
fn runs_the_supplied_binary() {
    let binary = std::env::var_os("KOGEN_CONTEXT_BIN").unwrap();
    let result = std::process::Command::new(binary).arg("version").output().unwrap();
    assert!(result.status.success());
}
`);
    checked('cargo', ['generate-lockfile', '--offline'], root, env);
    for (const script of ['release-check.sh', 'release.sh', 'release-lib.sh']) {
      fs.copyFileSync(path.join(repo, 'scripts', script), path.join(root, 'scripts', script));
    }
    checked('git', ['init', '-q'], root, env);
    checked('git', ['add', '.'], root, env);
    const tree = checked('git', ['write-tree'], root, env);
    const commit = checked('git', ['commit-tree', tree], root, env, 'Release fixture\n');
    checked('git', ['update-ref', 'HEAD', commit], root, env);
    fs.mkdirSync(path.join(root, rel));
    fs.writeFileSync(record, '');
  });

  Given(P + 'HEAD has the local tag {string}', function (tag) {
    const { root, env } = this.releaseRelative;
    checked('git', ['tag', tag, 'HEAD'], root, env);
  });

  function runRelease(world, tmpdir, script, args) {
    const { temp, root, env, record } = world.releaseRelative;
    const real = checked('sh', ['-c', 'command -v mktemp'], root, env);
    const tools = path.join(temp, 'bin');
    fs.mkdirSync(tools);
    fs.writeFileSync(path.join(tools, 'mktemp'), [
      '#!/bin/sh',
      'dir=$("$RELTEST_MKTEMP" "$@") || exit "$?"',
      'if [ "$1" = -d ]; then printf "%s\\n" "$dir" >> "$RELTEST_LOG"; fi',
      'printf "%s\\n" "$dir"',
      '',
    ].join('\n'), { mode: 0o755 });
    world.releaseRelative.result = run('sh', [script, ...args], root, {
      ...env, TMPDIR: tmpdir, PATH: `${tools}${path.delimiter}${env.PATH}`,
      RELTEST_MKTEMP: real, RELTEST_LOG: record,
    });
  }

  When(P + 'I run TMPDIR={word} sh {word}', options, function (tmpdir, script) {
    runRelease(this, tmpdir, script, []);
  });

  When(P + 'I run TMPDIR={word} sh {word} {word}', options, function (tmpdir, script, tag) {
    runRelease(this, tmpdir, script, [tag]);
  });

  Then(P + 'it exits with status {int}', function (status) {
    observeStatus(this.releaseRelative.result, status);
  });

  Then(P + 'stdout begins with {string}', function (prefix) {
    observeStdout(this.releaseRelative.result.stdout, prefix);
  });

  Then(P + 'the build created its temporary directory inside {string} and removed it on exit', function (rel) {
    const { root, record } = this.releaseRelative;
    observeTemp(root, rel, fs.readFileSync(record, 'utf8'));
  });

  Then(P + '{string} contains the executable release binary for {string} and its {string}', function (rel, tag, manifest) {
    const { root, env } = this.releaseRelative;
    const rust = checked('rustc', ['-vV'], root, env);
    const host = /^host: (.+)$/m.exec(rust)[1];
    const platform = {
      'aarch64-apple-darwin': 'darwin-arm64',
      'x86_64-unknown-linux-gnu': 'linux-x86_64',
      'aarch64-unknown-linux-gnu': 'linux-arm64',
    }[host];
    assert.ok(platform, `unsupported build host ${host}`);
    observeArtifacts(root, rel, tag, manifest, platform);
  });
}
