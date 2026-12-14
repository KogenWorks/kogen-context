'use strict';

const assert = require('node:assert/strict');
const { execFileSync, spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const slug = 'context-cache-refuse-dangling-symlink-into-root';
const prefix = `${slug}: `;
const repo = path.resolve(__dirname, '../..');

function tempDir() {
  return fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'context-cache-links-')));
}

function compile(dir) {
  fs.mkdirSync(path.join(dir, 'app'));
  const source = path.join(dir, 'observe.rs');
  const binary = path.join(dir, 'observe');
  fs.writeFileSync(source, Buffer.concat([
    fs.readFileSync(path.join(repo, 'src/index/cache.rs')),
    Buffer.from('\n'),
    fs.readFileSync(path.join(__dirname, `${slug}__driver/observe.rs`)),
  ]));
  execFileSync('rustc', ['--edition=2024', '-A', 'dead_code', source, '-o', binary], {
    cwd: repo, timeout: 90000,
  });
  return binary;
}

function observe(binary, dir, candidate, root) {
  return spawnSync(binary, [path.join(dir, candidate), path.join(dir, root)], {
    encoding: 'utf8', timeout: 5000,
  });
}

function expectOutput(result, expected) {
  assert.ifError(result.error);
  assert.equal(result.status, 0, `cache probe did not exit normally: ${result.signal || result.stderr}`);
  assert.equal(result.stderr, '', 'cache probe stderr');
  assert.equal(result.stdout, expected, 'Cache::at result');
}

function accepted(dir, relative) {
  return `Some\n${path.join(dir, relative)}\n`;
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = tempDir();
  try {
    const binary = compile(dir);
    fs.mkdirSync(path.join(dir, 'app2'));
    fs.symlinkSync('app2', path.join(dir, 'outside'));
    const samples = [
      [observe(binary, dir, 'app', 'app'), 'None\n', accepted(dir, 'app')],
      [observe(binary, dir, 'outside/kogen-context', 'app'), accepted(dir, 'app2/kogen-context'), accepted(dir, 'outside/kogen-context')],
      [observe(binary, dir, 'outside/kogen-context', 'app'), accepted(dir, 'app2/kogen-context'), 'None\n'],
    ];
    for (const [result, good, wrong] of samples) {
      expectOutput(result, good);
      if (mode === 'bad') {
        assert.throws(() => expectOutput(result, wrong), { code: 'ERR_ASSERTION', message: /^Cache::at result/ });
      }
    }
    console.log(mode === 'good' ? 'accepted refusal and exact resolved path' : 'rejected false acceptance, unresolved alias and false refusal');
    if (mode === 'bad') process.exitCode = 23;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
} else {
  const { Given, When, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a temporary parent containing the directory {string}', { timeout: 110000 }, function (root) {
    this.cacheLinksDir = tempDir();
    this.cacheLinksBinary = compile(this.cacheLinksDir);
    this.cacheLinksRoot = root;
  });

  Given(prefix + 'these symbolic links', function (table) {
    for (const { link, target, style } of table.hashes()) {
      assert.ok(style === 'absolute' || style === 'relative');
      const location = path.join(this.cacheLinksDir, link);
      fs.mkdirSync(path.dirname(location), { recursive: true });
      fs.symlinkSync(style === 'absolute' ? path.join(this.cacheLinksDir, target) : target, location);
    }
  });

  When(prefix + 'Cache::at receives {string}', { timeout: 10000 }, function (candidate) {
    this.cacheLinksResult = observe(this.cacheLinksBinary, this.cacheLinksDir, candidate, this.cacheLinksRoot);
  });

  Then(prefix + 'it returns None', function () {
    expectOutput(this.cacheLinksResult, 'None\n');
  });

  Then(prefix + 'it returns Some with resolved directory {string}', function (resolved) {
    expectOutput(this.cacheLinksResult, accepted(this.cacheLinksDir, resolved));
  });

  After(function () {
    if (this.cacheLinksDir) fs.rmSync(this.cacheLinksDir, { recursive: true, force: true });
  });
}
