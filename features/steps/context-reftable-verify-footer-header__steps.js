const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const slug = 'context-reftable-verify-footer-header';
const prefix = `${slug}: `;
const root = path.resolve(__dirname, '../..');

function fixture(dir, format, version, header) {
  const env = Object.fromEntries(Object.entries(process.env).filter(([name]) => !name.startsWith('GIT_')));
  Object.assign(env, {
    GIT_CONFIG_NOSYSTEM: '1',
    GIT_CONFIG_GLOBAL: '/dev/null',
    GIT_AUTHOR_NAME: 'Fixture',
    GIT_AUTHOR_EMAIL: 'fixture@example.invalid',
    GIT_COMMITTER_NAME: 'Fixture',
    GIT_COMMITTER_EMAIL: 'fixture@example.invalid',
    GIT_AUTHOR_DATE: '2000-01-01T00:00:00Z',
    GIT_COMMITTER_DATE: '2000-01-01T00:00:00Z',
  });
  const git = (args, input = '') => execFileSync('git', ['-C', dir, ...args], { env, input, encoding: 'utf8' }).trim();
  git(['init', '-q', '-b', 'main', '--ref-format=reftable', `--object-format=${format}`]);
  const tree = git(['mktree']);
  const old = git(['commit-tree', tree], 'a\n');
  const next = git(['commit-tree', tree], 'b\n');
  const tags = Array.from({ length: 32 }, (_, i) => `create refs/tags/${i + 1} ${old}\n`).join('');
  git(['checkout', '-q', '--detach', old]);
  git(['update-ref', '--stdin'], tags);
  git(['pack-refs', '--all']);
  assert.equal(git(['rev-parse', '--verify', 'HEAD']), old, 'older detached HEAD in Git fixture');
  git(['-c', 'reftable.geometricFactor=1', 'checkout', '-q', '--detach', next]);
  const id = git(['rev-parse', '--verify', 'HEAD']);
  assert.equal(id, next, 'newest detached HEAD in Git fixture');
  assert.notEqual(id, old, 'fixture commit IDs must differ');

  const gitDir = path.join(dir, '.git');
  const tables = path.join(gitDir, 'reftable');
  const names = fs.readFileSync(path.join(tables, 'tables.list'), 'utf8').trimEnd().split('\n');
  assert.equal(names.length, 2, 'Git fixture must retain an older table');
  const file = path.join(tables, names[1]);
  const bytes = fs.readFileSync(file);
  const footer = bytes.length - (header + 44);
  assert.equal(bytes[4], version, 'newest Git table version');
  assert.ok(footer >= header, 'Git fixture needs room for both headers');
  assert.deepEqual(bytes.subarray(footer, footer + header), bytes.subarray(0, header), 'intact Git footer header');

  const binary = path.join(dir, 'observe-head');
  execFileSync('rustc', ['--edition=2024', path.join(__dirname, `${slug}__driver/head.rs`), '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return { id, gitDir, binary, file, bytes, footer, header };
}

function observe(s) {
  return execFileSync(s.binary, [s.gitDir], { env: { ...process.env, PATH: '' }, encoding: 'utf8' });
}

function expectHead(actual, expected, label) {
  assert.equal(actual, `${expected}\n`, label);
}

function expectCorruptions(results, expected) {
  const mismatches = results.flatMap(({ offset, actual }) => actual === `${expected}\n`
    ? [] : [`byte ${offset}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`]);
  assert.deepEqual(mismatches, [], 'corrupted repeated footer header must make HEAD unresolved');
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
  try {
    const s = fixture(dir, 'sha1', 1, 24);
    const intact = observe(s);
    fs.unlinkSync(s.file);
    const absent = observe(s);
    if (mode === 'good') {
      expectHead(intact, s.id, 'intact Git table');
      expectCorruptions([{ offset: 0, actual: absent }], 'unresolved');
      console.log('Accepted resolved and unresolved HEAD outputs');
    } else {
      assert.throws(() => expectHead(absent, s.id, 'intact Git table'), assert.AssertionError);
      assert.throws(() => expectCorruptions([{ offset: 0, actual: intact }], 'unresolved'), assert.AssertionError);
      console.log('Rejected unresolved intact HEAD and resolved corrupted HEAD');
      process.exitCode = 1;
    }
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

if (require.main === module) {
  controls(process.argv[2]);
} else {
  const { Given, When, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a Git reftable checkout using {string} with version {int} and a {int}-byte header', { timeout: 60000 }, function (format, version, header) {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
    this.fixture = fixture(this.dir, format, version, header);
  });

  Then(prefix + 'an intact table resolves HEAD to the exact Git commit ID', function () {
    expectHead(observe(this.fixture), this.fixture.id, 'intact table HEAD must match Git');
  });

  When(prefix + "each byte of the newest table's repeated footer header is flipped in isolation", function () {
    const s = this.fixture;
    this.results = [];
    for (let offset = 0; offset < s.header; offset++) {
      const corrupt = Buffer.from(s.bytes);
      corrupt[s.footer + offset] ^= 1;
      fs.writeFileSync(s.file, corrupt);
      this.results.push({ offset, actual: observe(s) });
    }
  });

  Then(prefix + 'every corrupted table reports {string} for HEAD', function (expected) {
    assert.equal(this.results.length, this.fixture.header, 'one HEAD observation per footer header byte');
    expectCorruptions(this.results, expected);
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
