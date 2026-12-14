const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const slug = 'context-reftable-list-path-guard-v2';
const prefix = `${slug}: `;
const root = path.resolve(__dirname, '../..');

function seed(dir) {
  const env = Object.fromEntries(Object.entries(process.env).filter(([name]) => !name.startsWith('GIT_')));
  Object.assign(env, {
    GIT_CONFIG_NOSYSTEM: '1',
    GIT_CONFIG_GLOBAL: '/dev/null',
    GIT_AUTHOR_DATE: '2000-01-01T00:00:00Z',
    GIT_COMMITTER_DATE: '2000-01-01T00:00:00Z',
  });
  const git = (...args) => execFileSync('git', ['-C', dir, ...args], { env, encoding: 'utf8' }).trim();
  git('init', '-q', '--ref-format=reftable', '--object-format=sha1', '-b', 'main');
  git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', '-c', 'commit.gpgsign=false', 'commit', '--allow-empty', '-qm', 'fixture');
  git('pack-refs', '--all');
  const id = git('rev-parse', '--verify', 'HEAD');
  assert.match(id, /^[0-9a-f]{40}$/);
  const gitDir = path.join(dir, '.git');
  const tables = path.join(gitDir, 'reftable');
  const list = path.join(tables, 'tables.list');
  const name = fs.readFileSync(list, 'utf8').trim();
  assert.match(name, /^[^/\\\r\n]+\.ref$/, 'Git must supply exactly one table');
  const binary = path.join(dir, 'observe-head');
  execFileSync('rustc', ['--edition=2024', path.join(__dirname, `${slug}__driver/head.rs`), '-o', binary], { cwd: root });
  return { id, gitDir, tables, list, name, binary };
}

function expectHead(fixture, expected) {
  const output = execFileSync(fixture.binary, [fixture.gitDir], {
    env: { ...process.env, PATH: '' }, encoding: 'utf8',
  });
  assert.equal(output, `${expected}\n`, 'git::read_head result');
}

function relocate(fixture, entry) {
  const target = path.resolve(fixture.tables, entry);
  fs.mkdirSync(path.dirname(target), { recursive: true });
  fs.renameSync(path.join(fixture.tables, fixture.name), target);
  assert.ok(fs.statSync(target).isFile(), `fixture table exists at ${target}`);
  fs.writeFileSync(fixture.list, `${entry}\n`);
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
  try {
    const fixture = seed(dir);
    expectHead(fixture, fixture.id);
    if (mode === 'good') fs.writeFileSync(fixture.list, 'missing.ref\n');
    try {
      expectHead(fixture, 'unresolved');
    } catch (error) {
      if (mode !== 'bad' || !(error instanceof assert.AssertionError)) throw error;
      console.log('Resolved HEAD rejected when unresolved was expected');
      process.exitCode = 1;
    }
    if (mode === 'good') console.log('Resolved and unresolved HEAD accepted as expected');
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
} else {
  const { Given, When, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a packed reftable checkout with a known HEAD', { timeout: 110000 }, function () {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
    this.fixture = seed(this.dir);
    expectHead(this.fixture, this.fixture.id);
  });

  When(prefix + 'the real table is moved and listed as {string}', function (entry) {
    relocate(this.fixture, entry);
  });

  When(prefix + 'the real table is moved and listed by its absolute path', function () {
    relocate(this.fixture, path.join(this.fixture.gitDir, 'outside.ref'));
  });

  When(prefix + 'the real table is moved and listed as a name with a backslash', function () {
    relocate(this.fixture, 'sub\\table.ref');
  });

  When(prefix + 'the entry {string} is appended to the valid table list', function (entry) {
    fs.appendFileSync(this.fixture.list, `\n${entry}\n`);
  });

  When(prefix + 'the table is listed as {string} with padding and blank lines', function (entry) {
    relocate(this.fixture, entry);
    fs.writeFileSync(this.fixture.list, `\r\n \t\r\n \t${entry}\t \r\n\r\n`);
  });

  Then(prefix + 'HEAD is unresolved', function () {
    expectHead(this.fixture, 'unresolved');
  });

  Then(prefix + 'HEAD still resolves to the exact Git commit id', function () {
    expectHead(this.fixture, this.fixture.id);
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
