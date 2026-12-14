'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const prefix = 'context-cache-refuse-subdir-symlink-into-root: ';
const repo = path.resolve(__dirname, '../..');
const driver = path.join(__dirname, 'context-cache-refuse-subdir-symlink-into-root__driver/observe.rs');
const temp = () => fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'kogen-cache-subdir-')));
const clean = dir => fs.rmSync(dir, { recursive: true, force: true });
const entries = root => fs.readdirSync(root, { recursive: true }).sort();
const expectResult = (stdout, expected) => assert.equal(stdout, `${expected}\n`, 'Cache::at result');
const expectUnchanged = (root, before) => assert.deepEqual(entries(root), before, 'root entries changed');

function run(program, args, timeout) {
  const result = spawnSync(program, args, { cwd: repo, encoding: 'utf8', timeout });
  assert.ifError(result.error);
  assert.equal(result.status, 0, `${program}: ${result.signal || result.stderr}`);
  return result;
}

function compile(dir) {
  const source = path.join(dir, 'observe.rs');
  const binary = path.join(dir, 'observe');
  fs.writeFileSync(source, `${fs.readFileSync(path.join(repo, 'src/index/cache.rs'), 'utf8')}\n${fs.readFileSync(driver, 'utf8')}`);
  run('rustc', ['--edition=2024', '-A', 'dead_code', source, '-o', binary], 90000);
  return binary;
}

function observe(binary, cache, root) {
  const result = run(binary, [cache, root], 5000);
  assert.equal(result.stderr, '', 'Cache::at observation stderr');
  return result.stdout;
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = temp();
  try {
    const root = path.join(dir, 'root');
    fs.mkdirSync(root);
    const before = entries(root);
    const binary = compile(dir);
    const inside = observe(binary, root, root);
    const outside = observe(binary, path.join(dir, 'kogen-context'), root);
    expectResult(inside, 'None');
    expectResult(outside, 'Some');
    expectUnchanged(root, before);
    if (mode === 'good') {
      console.log('accepted correct decisions and unchanged root');
    } else {
      assert.throws(() => expectResult(outside, 'None'), { code: 'ERR_ASSERTION', message: /^Cache::at result/ });
      assert.throws(() => expectResult(inside, 'Some'), { code: 'ERR_ASSERTION', message: /^Cache::at result/ });
      fs.mkdirSync(path.join(root, 'new-entry'));
      assert.throws(() => expectUnchanged(root, before), { code: 'ERR_ASSERTION', message: /^root entries changed/ });
      console.log('rejected false acceptance, false refusal and a new root entry');
      process.exitCode = 23;
    }
  } finally {
    clean(dir);
  }
} else {
  const { Given, When, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a temporary parent with a root and a sibling cache directory', function () {
    this.cacheSubdirFixture = temp();
    fs.mkdirSync(path.join(this.cacheSubdirFixture, 'root'));
    fs.mkdirSync(path.join(this.cacheSubdirFixture, 'kogen-context'));
  });

  Given(prefix + 'the directory {string} exists', function (relative) {
    fs.mkdirSync(path.join(this.cacheSubdirFixture, relative), { recursive: true });
  });

  Given(prefix + 'the symbolic link {string} points to {string}', function (link, target) {
    const location = path.join(this.cacheSubdirFixture, link);
    const parent = path.dirname(location);
    fs.mkdirSync(parent, { recursive: true });
    const relative = path.relative(parent, path.join(this.cacheSubdirFixture, target));
    fs.symlinkSync(relative, location);
  });

  When(prefix + 'Cache::at checks the cache against the root', { timeout: 100000 }, function () {
    this.cacheSubdirRoot = path.join(this.cacheSubdirFixture, 'root');
    this.cacheSubdirBefore = entries(this.cacheSubdirRoot);
    this.cacheSubdirResult = observe(compile(this.cacheSubdirFixture), path.join(this.cacheSubdirFixture, 'kogen-context'), this.cacheSubdirRoot);
  });

  Then(prefix + 'no files or directories are created inside the root', function () {
    expectUnchanged(this.cacheSubdirRoot, this.cacheSubdirBefore);
  });

  Then(prefix + 'Cache::at returns {string}', function (expected) {
    expectResult(this.cacheSubdirResult, expected);
  });

  After(function () {
    if (this.cacheSubdirFixture) clean(this.cacheSubdirFixture);
  });
}
