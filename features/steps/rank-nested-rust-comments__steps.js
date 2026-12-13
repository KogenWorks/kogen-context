'use strict';

const { After, BeforeAll, Given, Then, When } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const P = 'rank-nested-rust-comments: ';
const repoRoot = path.resolve(__dirname, '..', '..');
const targetDir = process.env.CARGO_TARGET_DIR
  ? path.resolve(repoRoot, process.env.CARGO_TARGET_DIR)
  : path.join(repoRoot, 'target');
const binary = path.join(targetDir, 'debug', 'kogen-context');
const buildArgs = ['build', '--locked', '--offline', '--bin', 'kogen-context'];

BeforeAll({ timeout: -1 }, function () {
  const r = spawnSync('cargo', buildArgs, { cwd: repoRoot, encoding: 'utf8' });
  if (r.status !== 0) {
    throw new Error(
      `cargo ${buildArgs.join(' ')} failed in ${repoRoot} (status ${r.status}, signal ${r.signal}, error ${r.error}):\n${r.stdout}${r.stderr}`,
    );
  }
});

After({ timeout: -1 }, function () {
  if (this.rncDir) fs.rmSync(this.rncDir, { recursive: true, force: true });
});

Given(P + 'a file {string} containing the lines:', { timeout: -1 }, function (name, doc) {
  if (!this.rncDir) {
    this.rncDir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'kogen-context-nested-comments-')));
  }
  fs.mkdirSync(path.dirname(path.join(this.rncDir, name)), { recursive: true });
  fs.writeFileSync(path.join(this.rncDir, name), `${doc}\n`);
});

function search(world, literal, max, order) {
  const request = { version: 1, root: world.rncDir, operation: 'search', literal, limits: { max_matches: max } };
  if (order) request.order = order;
  const r = spawnSync(binary, ['request'], {
    input: JSON.stringify(request),
    encoding: 'utf8',
    env: { ...process.env, XDG_CACHE_HOME: path.join(world.rncDir, '.no-cache-here') },
  });
  assert.equal(r.status, 0, `${binary} request exited ${r.status} (signal ${r.signal}, error ${r.error}): ${r.stdout}${r.stderr}`);
  world.rncPacket = JSON.parse(r.stdout);
  world.rncRequest = JSON.stringify(request);
}

When(P + 'I run a ranked search for {string} with max_matches {int}', { timeout: -1 }, function (literal, max) {
  search(this, literal, max, 'ranked');
});

When(P + 'I run a default-order search for {string} with max_matches {int}', { timeout: -1 }, function (literal, max) {
  search(this, literal, max, null);
});

Then(P + 'the matches are {string} and truncated is {word}', { timeout: -1 }, function (expected, truncated) {
  const packet = this.rncPacket;
  assert.equal(packet.operation, 'search', `unexpected packet: ${JSON.stringify(packet)}`);
  const places = packet.matches.map((m) => `${m.path}:${m.line}:${m.column}`).join(', ');
  assert.equal(places, expected, `matches (path:line:column) for ${this.rncRequest}; packet: ${JSON.stringify(packet.matches)}`);
  assert.equal(String(packet.truncated), truncated, `truncated for ${this.rncRequest}; packet: ${JSON.stringify(packet)}`);
});
