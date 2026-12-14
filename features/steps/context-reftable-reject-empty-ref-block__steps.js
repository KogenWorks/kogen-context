const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32 } = require('node:zlib');

const slug = 'context-reftable-reject-empty-ref-block';
const root = path.resolve(__dirname, '../..');

function directRef(name, idByte) {
  const key = Buffer.from(name);
  return Buffer.concat([Buffer.from([0, (key.length << 3) | 1]), key, Buffer.from([0]), Buffer.alloc(20, idByte)]);
}

function firstBlock(...records) {
  const bytes = Buffer.concat([Buffer.from([0x72, 0, 0, 0]), ...records, Buffer.from([0, 0])]);
  bytes.writeUIntBE(24 + bytes.length, 1, 3);
  return bytes;
}

function table(layout) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  const head = directRef('HEAD', 0x11);
  const branch = directRef('refs/heads/z', 0x22);
  const blocks = new Map([
    ['an empty first ref block', [Buffer.from([0x72, 0, 0, 30, 0, 0])]],
    ['a valid ref block followed by an empty ref block', [firstBlock(head), Buffer.from([0x72, 0, 0, 6, 0, 0])]],
    ['only a header and footer', []],
    ['one ref block containing HEAD', [firstBlock(head)]],
    ['one ref block containing HEAD and refs/heads/z', [firstBlock(head, branch)]],
  ]);
  assert.ok(blocks.has(layout), `unknown table layout: ${layout}`);
  const footer = Buffer.alloc(68);
  header.copy(footer);
  footer.writeUInt32BE(crc32(footer.subarray(0, -4)), 64);
  return Buffer.concat([header, ...blocks.get(layout), footer]);
}

function observe(bytes, name) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'reftable-empty-ref-block-'));
  try {
    const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
    fs.writeFileSync(path.join(dir, 'reftable-body.rs'), source.replace(/^\/\/!.*\n/gm, ''));
    const main = path.join(dir, 'lookup.rs');
    fs.copyFileSync(path.join(__dirname, `${slug}__driver`, 'lookup.rs'), main);
    const binary = path.join(dir, 'lookup');
    execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
    return execFileSync(binary, [name], { input: bytes, encoding: 'utf8' });
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

function check(bytes, name, expected) {
  const got = observe(bytes, name);
  const want = `${expected}\n`;
  assert.equal(got, want, `lookup of ${name}: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);
}

if (require.main === module) {
  const mode = process.argv[2];
  assert.ok(mode === 'good' || mode === 'bad');
  const emptyTable = table('only a header and footer');
  const badMagic = Buffer.from(emptyTable);
  badMagic[0] = 0;
  const checks = [
    [emptyTable, 'HEAD', 'absent', 'unreadable'],
    [table('one ref block containing HEAD'), 'HEAD', 'id 1111111111111111111111111111111111111111', 'absent'],
    [table('one ref block containing HEAD'), 'refs/heads/z', 'absent', 'unreadable'],
    [table('one ref block containing HEAD and refs/heads/z'), 'refs/heads/z', 'id 2222222222222222222222222222222222222222', 'absent'],
    [badMagic, 'HEAD', 'unreadable', 'absent'],
  ];
  for (const [bytes, name, good, bad] of checks) {
    if (mode === 'good') check(bytes, name, good);
    else assert.throws(() => check(bytes, name, bad), assert.AssertionError);
  }
  console.log(mode === 'good' ? 'Accepted actual hit, miss and unreadable results' : 'Rejected mismatched hit, miss and unreadable results');
  if (mode === 'bad') process.exitCode = 1;
} else {
  const { Given, Then } = require('@cucumber/cucumber');
  for (const layout of [
    'an empty first ref block',
    'a valid ref block followed by an empty ref block',
    'only a header and footer',
    'one ref block containing HEAD',
    'one ref block containing HEAD and refs/heads/z',
  ]) {
    Given(`${slug}: a version 1 table with ${layout.replaceAll('/', '\\/')}`, function () {
      this.bytes = table(layout);
    });
  }
  Then(`${slug}: lookup of {string} reports {string}`, function (name, expected) {
    check(this.bytes, name, expected);
  });
}
