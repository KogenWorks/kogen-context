'use strict';

const { After, BeforeAll, Given, Then, When, setDefaultTimeout } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const P = 'context-rank-live-go-over-block-examples: ';
const repoRoot = path.resolve(__dirname, '..', '..');
const targetDir = process.env.CARGO_TARGET_DIR
  ? path.resolve(repoRoot, process.env.CARGO_TARGET_DIR)
  : path.join(repoRoot, 'target');
const binary = path.join(targetDir, 'debug', 'kogen-context');
const buildArgs = ['build', '--locked', '--offline', '--bin', 'kogen-context'];

setDefaultTimeout(-1);

BeforeAll({ timeout: -1 }, function () {
  const r = spawnSync('cargo', buildArgs, { cwd: repoRoot, encoding: 'utf8' });
  if (r.status !== 0) {
    throw new Error(
      `cargo ${buildArgs.join(' ')} failed in ${repoRoot} (status ${r.status}, signal ${r.signal}, error ${r.error}):\n${r.stdout}${r.stderr}`,
    );
  }
});

After(function () {
  if (this.crlDir) fs.rmSync(this.crlDir, { recursive: true, force: true });
});

Given(P + 'a file {string} containing the lines:', function (name, doc) {
  if (!this.crlDir) {
    this.crlDir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'kogen-context-rank-live-')));
  }
  fs.writeFileSync(path.join(this.crlDir, name), `${doc}\n`);
});

When(P + 'I run a ranked search for {string} with max_matches {int}', function (literal, max) {
  const request = JSON.stringify({
    version: 1,
    root: this.crlDir,
    operation: 'search',
    literal,
    order: 'ranked',
    limits: { max_matches: max },
  });
  const r = spawnSync(binary, ['request'], {
    input: request,
    encoding: 'utf8',
    env: { ...process.env, XDG_CACHE_HOME: path.join(this.crlDir, '.no-cache-here') },
  });
  assert.equal(r.status, 0, `${binary} request exited ${r.status} (signal ${r.signal}, error ${r.error}): ${r.stdout}${r.stderr}`);
  this.crlPacket = JSON.parse(r.stdout);
  this.crlMax = max;
});

Then(P + 'the matches are {string} and truncated is {word}', function (expected, truncated) {
  const packet = this.crlPacket;
  assert.equal(packet.operation, 'search', `unexpected packet: ${JSON.stringify(packet)}`);
  const places = packet.matches.map((m) => `${m.path}:${m.line}`).join(', ');
  assert.equal(places, expected, `ranked matches with max_matches ${this.crlMax}; packet: ${JSON.stringify(packet.matches)}`);
  assert.equal(String(packet.truncated), truncated, `truncated with max_matches ${this.crlMax}; packet: ${JSON.stringify(packet)}`);
});

Then(P + 'the packet keeps the version 1 search schema', function () {
  const packet = this.crlPacket;
  assert.deepEqual(Object.keys(packet), ['version', 'operation', 'query', 'matches', 'truncated', 'limits'], JSON.stringify(packet));
  assert.equal(packet.version, 1);
  assert.deepEqual(Object.keys(packet.limits), ['max_matches', 'max_line_chars'], JSON.stringify(packet.limits));
  assert.ok(packet.matches.length > 0, 'no matches to check the schema of');
  for (const m of packet.matches) {
    assert.deepEqual(Object.keys(m), ['path', 'line', 'column', 'text'], JSON.stringify(m));
  }
});
