const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32 } = require('node:zlib');

const slug = 'context-reftable-reject-empty-name-and-symref';
const root = path.resolve(__dirname, '../..');
const driver = path.join(__dirname, `${slug}__driver`);

function compile(dir) {
  const main = path.join(dir, 'main.rs');
  const binary = path.join(dir, 'observe');
  fs.copyFileSync(path.join(driver, 'main.rs'), main);
  const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  const adapter = fs.readFileSync(path.join(driver, 'observe.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable.rs'), `${source}\n${adapter}`);
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function writeTable(dir, name, kind, payload, badFooter = false) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  header.writeBigUInt64BE(1n, 8);
  header.writeBigUInt64BE(1n, 16);
  const key = Buffer.from(name);
  const record = Buffer.concat([Buffer.from([0, (key.length << 3) | kind]), key, Buffer.from([0]), payload]);
  const block = Buffer.from([0x72, 0, 0, 0]);
  const restarts = Buffer.from([0, 0, 28, 0, 1]);
  block.writeUIntBE(header.length + block.length + record.length + restarts.length, 1, 3);
  const footer = Buffer.alloc(68);
  header.copy(footer);
  if (badFooter) footer[0] = 0x58;
  footer.writeUInt32BE(crc32(footer.subarray(0, 64)), 64);
  const file = path.join(dir, 'table.ref');
  fs.writeFileSync(file, Buffer.concat([header, block, record, restarts, footer]));
  return file;
}

function fixture(dir, name, type, badFooter) {
  const target = Buffer.from('refs/heads/z');
  const id = Buffer.alloc(20, 0x11);
  const inputs = {
    deletion: [0, Buffer.alloc(0)],
    'object ID': [1, id],
    'peeled object ID': [2, Buffer.concat([id, Buffer.alloc(20, 0x22)])],
    symbolic: [3, Buffer.concat([Buffer.from([target.length]), target])],
    'empty symbolic': [3, Buffer.from([0])],
  };
  return writeTable(dir, name, ...inputs[type], badFooter);
}

function expectLookup(binary, file, name, expected) {
  const actual = execFileSync(binary, [file, name], { encoding: 'utf8' });
  assert.equal(actual, `${expected}\n`, `lookup of ${name}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
  try {
    const binary = compile(dir);
    for (const [type, wanted, expected] of [
      ['deletion', 'HEAD', 'deleted'],
      ['object ID', 'HEAD', 'id 1111111111111111111111111111111111111111'],
      ['peeled object ID', 'HEAD', 'id 1111111111111111111111111111111111111111'],
      ['symbolic', 'HEAD', 'symbolic "refs/heads/z"'],
      ['deletion', 'refs/heads/z', 'absent'],
    ]) {
      const file = fixture(dir, 'HEAD', type, mode === 'bad');
      if (mode === 'good') expectLookup(binary, file, wanted, expected);
      else assert.throws(() => expectLookup(binary, file, wanted, expected), { actual: 'unreadable\n' });
    }
    const file = fixture(dir, 'HEAD', 'deletion', mode === 'good');
    if (mode === 'good') expectLookup(binary, file, 'refs/heads/z', 'unreadable');
    else assert.throws(() => expectLookup(binary, file, 'refs/heads/z', 'unreadable'), { actual: 'absent\n' });
    console.log(mode === 'good' ? 'Accepted known lookup results' : 'Rejected mismatched lookup results');
    if (mode === 'bad') process.exitCode = 1;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

if (require.main === module) {
  controls(process.argv[2]);
} else {
  const { Given, Then, After } = require('@cucumber/cucumber');
  Given(`${slug}: a reftable with one {string} record named {string}`, function (type, name) {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
    this.binary = compile(this.dir);
    this.file = fixture(this.dir, name, type);
  });
  Then(`${slug}: lookup of {string} reports {string}`, function (name, expected) {
    expectLookup(this.binary, this.file, name, expected);
  });
  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
