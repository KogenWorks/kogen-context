const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const slug = 'context-reftable-ignore-blank-lines';
const prefix = `${slug}: `;
const root = path.resolve(__dirname, '../..');

function fixture(dir) {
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
  git('-c', 'reftable.geometricFactor=1', 'update-ref', 'refs/heads/second', 'HEAD');
  const id = git('rev-parse', '--verify', 'HEAD');
  const gitDir = path.join(dir, '.git');
  const list = path.join(gitDir, 'reftable', 'tables.list');
  const names = fs.readFileSync(list, 'utf8').trimEnd().split('\n');
  assert.ok(names.length > 1, 'Git fixture must contain multiple reftable files');
  const binary = path.join(dir, 'observe-head');
  execFileSync('rustc', ['--edition=2024', path.join(__dirname, `${slug}__driver/head.rs`), '-o', binary], {
    cwd: root, stdio: ['ignore', 'pipe', 'pipe'],
  });
  return { id, list, names, binary, gitDir };
}

function observe(s) {
  return execFileSync(s.binary, [s.gitDir], { env: { ...process.env, PATH: '' }, encoding: 'utf8' });
}

function expectHead(output, expected) {
  assert.equal(output, `${expected}\n`, 'reftable HEAD lookup');
}

function change(s, kind) {
  switch (kind) {
    case 'an appended blank line':
      fs.appendFileSync(s.list, '\n');
      break;
    case 'interspersed blank and whitespace-only lines':
      fs.writeFileSync(s.list, s.names.join('\n\n \t\n') + '\n');
      break;
    case 'CRLF endings and padded table names':
      fs.writeFileSync(s.list, s.names.map(name => ` \t${name}\t \r\n`).join(''));
      break;
    case 'a missing table':
      fs.appendFileSync(s.list, 'missing.ref\n');
      break;
    case 'an unreadable table':
      fs.mkdirSync(path.join(path.dirname(s.list), 'unreadable.ref'));
      fs.appendFileSync(s.list, 'unreadable.ref\n');
      break;
    default:
      throw new Error(`Unknown tables.list fixture: ${kind}`);
  }
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'context-reftable-observer-'));
  try {
    const s = fixture(dir);
    const resolved = observe(s);
    change(s, 'a missing table');
    const unresolved = observe(s);
    const checks = mode === 'good'
      ? [[resolved, s.id], [unresolved, 'unresolved']]
      : [[resolved, 'unresolved'], [unresolved, s.id]];
    let rejected = 0;
    for (const [actual, expected] of checks) {
      try {
        expectHead(actual, expected);
      } catch (error) {
        if (!(error instanceof assert.AssertionError) || mode === 'good') throw error;
        rejected++;
      }
    }
    if (mode === 'bad') {
      assert.equal(rejected, 2);
      console.log('Both wrong HEAD expectations rejected');
      process.exitCode = 1;
    } else {
      console.log('Both real HEAD outcomes accepted');
    }
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
} else {
  const { Given, When, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a reftable checkout whose HEAD resolves to its Git commit id', { timeout: 110000 }, function () {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), 'context-reftable-'));
    this.fixture = fixture(this.dir);
    expectHead(observe(this.fixture), this.fixture.id);
  });

  When(prefix + 'the table list contains {string}', function (kind) {
    change(this.fixture, kind);
    this.head = observe(this.fixture);
  });

  Then(prefix + 'HEAD still resolves to that exact commit id', function () {
    expectHead(this.head, this.fixture.id);
  });

  Then(prefix + 'HEAD is unresolved', function () {
    expectHead(this.head, 'unresolved');
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
