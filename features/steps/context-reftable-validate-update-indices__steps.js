const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32 } = require('node:zlib');

const prefix = 'context-reftable-validate-update-indices: ';
const root = path.resolve(__dirname, '../..');

function varint(value) {
  const bytes = [Number(value & 127n)];
  while (value >= 128n) {
    value = (value >> 7n) - 1n;
    bytes.unshift(128 | Number(value & 127n));
  }
  return Buffer.from(bytes);
}

function table(version, min, max, delta) {
  const header = Buffer.alloc(version === 1 ? 24 : 28);
  header.write('REFT');
  header[4] = version;
  header.writeBigUInt64BE(BigInt(min), 8);
  header.writeBigUInt64BE(BigInt(max), 16);
  if (version === 2) header.write('s256', 24);
  const record = Buffer.concat([
    Buffer.from([0, 33]), Buffer.from('HEAD'), varint(BigInt(delta)),
    Buffer.alloc(version === 1 ? 20 : 32, 0x11),
  ]);
  const block = Buffer.from([0x72, 0, 0, 0]);
  const restart = Buffer.from([0, 0, header.length + block.length, 0, 1]);
  block.writeUIntBE(header.length + block.length + record.length + restart.length, 1, 3);
  const footer = Buffer.alloc(header.length + 44);
  header.copy(footer);
  footer.writeUInt32BE(crc32(footer.subarray(0, -4)), footer.length - 4);
  return Buffer.concat([header, block, record, restart, footer]);
}

function compile(dir) {
  const main = path.join(dir, 'lookup.rs');
  const binary = path.join(dir, 'lookup');
  fs.copyFileSync(path.join(__dirname, 'context-reftable-validate-update-indices__driver', 'lookup.rs'), main);
  const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable-body.rs'), source.replace(/^\/\/!.*\n/gm, ''));
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function temporaryDirectory() {
  return fs.mkdtempSync(path.join(os.tmpdir(), 'reftable-update-indices-'));
}

function expect(binary, bytes, name, expected) {
  const actual = execFileSync(binary, [name], { input: bytes, encoding: 'utf8' });
  assert.equal(actual, `${expected}\n`, `lookup of ${name}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = temporaryDirectory();
  try {
    const binary = compile(dir);
    const known = table(2, '255', '257', '2');
    const damaged = Buffer.from(known);
    damaged[damaged.length - 72] = 0;
    const id = 'id 1111111111111111111111111111111111111111111111111111111111111111';
    const checks = [
      [known, 'HEAD', id, 'unreadable'],
      [known, 'refs/heads/z', 'absent', 'unreadable'],
      [damaged, 'HEAD', 'unreadable', id],
    ];
    for (const [bytes, name, good, bad] of checks) {
      if (mode === 'good') expect(binary, bytes, name, good);
      else assert.throws(() => expect(binary, bytes, name, bad), assert.AssertionError);
    }
    console.log(mode === 'good' ? 'Accepted hit, miss and unreadable results' : 'Rejected mismatched hit, miss and unreadable results');
    if (mode === 'bad') process.exitCode = 1;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

if (require.main === module) {
  controls(process.argv[2]);
} else {
  const { Given, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a version {int} table with minimum {string}, maximum {string} and HEAD delta {string}', function (version, min, max, delta) {
    this.dir = temporaryDirectory();
    this.binary = compile(this.dir);
    this.bytes = table(version, min, max, delta);
  });

  Then(prefix + 'lookup of {string} reports {string}', function (name, expected) {
    expect(this.binary, this.bytes, name, expected);
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
