'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

function observe({ status, signal, stdout }, digest) {
  const got = [signal, Number.isInteger(status) && status !== 0 ? 'nonzero' : status, stdout];
  const want = digest === undefined ? [null, 'nonzero', ''] : [null, 0, `${digest}\n`];
  assert.deepEqual(got, want, `signal, exit, stdout got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);
}

if (require.main === module) {
  const digest = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
  const refused = { status: 1, signal: null, stdout: '' };
  const accepted = { status: 0, signal: null, stdout: `${digest}\n` };
  if (process.argv[2] === 'good') {
    observe(refused);
    observe(accepted, digest);
    console.log('accepted exact checksum outcomes');
  } else {
    assert.equal(process.argv[2], 'bad');
    for (const [result, expected] of [
      [{ ...refused, status: 0 }, undefined],
      [{ ...refused, stdout: '\n' }, undefined],
      [{ ...refused, status: null, signal: 'SIGTERM' }, undefined],
      [{ ...accepted, status: 1 }, digest],
      [{ ...accepted, stdout: `${digest.toUpperCase()}\n` }, digest],
      [{ ...accepted, stdout: digest }, digest],
    ]) assert.throws(() => observe(result, expected), { code: 'ERR_ASSERTION' });
    console.log('rejected wrong checksum outcomes');
    process.exitCode = 23;
  }
} else {
  const { After, Given, Then, When } = require('@cucumber/cucumber');
  const prefix = 'context-release-lib-validate-sha256-digest: ';
  const library = path.resolve(__dirname, '../../scripts/release-lib.sh');

  After(function () {
    if (this.digestFixture) fs.rmSync(this.digestFixture.dir, { recursive: true, force: true });
  });

  Given(prefix + 'a file named {string} containing {string}', function (name, data) {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'release-digest-'));
    const file = path.join(dir, name);
    this.digestFixture = { dir, file, env: process.env };
    fs.writeFileSync(file, data);
  });

  Given(prefix + '{string} exits 0 and prints {string}', function (tool, output) {
    const fixture = this.digestFixture;
    const bin = path.join(fixture.dir, 'bin');
    fs.mkdirSync(bin);
    for (const utility of ['awk', 'cut', 'grep', 'sed', 'tr']) {
      const found = spawnSync('/bin/sh', ['-c', 'command -v "$1"', 'sh', utility], { encoding: 'utf8' });
      if (found.error) throw found.error;
      if (found.status === 0) fs.symlinkSync(found.stdout.trim(), path.join(bin, utility));
    }
    fs.writeFileSync(path.join(bin, tool), '#!/bin/sh\nprintf "%s" "$FIXTURE_SHA256_STDOUT"\n', { mode: 0o755 });
    fixture.env = {
      PATH: bin,
      LC_ALL: 'C',
      FIXTURE_SHA256_STDOUT: output === '' ? '' : `${output.replace(/\\t/g, '\t')}\n`,
    };
  });

  When(prefix + 'sha256_of hashes the file', function () {
    const { env, file } = this.digestFixture;
    this.digestFixture.result = spawnSync('/bin/sh', ['-c', '. "$1" || exit; sha256_of "$2"', 'sh', library, file], {
      encoding: 'utf8', env,
    });
    if (this.digestFixture.result.error) throw this.digestFixture.result.error;
  });

  Then(prefix + 'sha256_of exits nonzero with empty stdout', function () {
    observe(this.digestFixture.result);
  });

  Then(prefix + 'sha256_of exits 0 with digest {string}', function (digest) {
    observe(this.digestFixture.result, digest);
  });
}
