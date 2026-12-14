const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const slug = 'context-reftable-validate-restart-offsets';
const prefix = `${slug}: `;
const root = path.resolve(__dirname, '../..');

function record(name, idByte) {
  return Buffer.concat([Buffer.from([0, (name.length << 3) | 1]), Buffer.from(name), Buffer.from([0]), Buffer.alloc(20, idByte)]);
}

function block(headerLength, records, offsets) {
  const blockHeader = Buffer.from([0x72, 0, 0, 0]);
  const restarts = Buffer.alloc(offsets.length * 3 + 2);
  offsets.forEach((offset, i) => restarts.writeUIntBE(offset, i * 3, 3));
  restarts.writeUInt16BE(offsets.length, restarts.length - 2);
  const bytes = Buffer.concat([blockHeader, ...records, restarts]);
  bytes.writeUIntBE(headerLength + bytes.length, 1, 3);
  return bytes;
}

function table(layout, offsets) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  header[7] = layout === 'first single' ? 64 : 128;
  const head = record('HEAD', 0x11);
  const z = record('refs/heads/z', 0x22);
  let blocks;
  switch (layout) {
    case 'first single':
      blocks = [block(header.length, [head], offsets)];
      break;
    case 'first multi':
      blocks = [block(header.length, [head, z], offsets)];
      break;
    case 'aligned second': {
      const first = block(header.length, [head], [28]);
      blocks = [first, Buffer.alloc(header[7] - header.length - first.length), block(0, [record('refs/heads/y', 0x22), z], offsets)];
      break;
    }
    default:
      assert.fail(`unknown fixture layout: ${layout}`);
  }
  return Buffer.concat([header, ...blocks, header, Buffer.alloc(44)]);
}

function compile(dir) {
  const main = path.join(dir, 'lookup.rs');
  const binary = path.join(dir, 'lookup');
  fs.copyFileSync(path.join(__dirname, `${slug}__driver`, 'lookup.rs'), main);
  const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable-body.rs'), source.replace(/^\/\/!.*\n/gm, ''));
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function temporaryDirectory() {
  return fs.mkdtempSync(path.join(os.tmpdir(), 'reftable-restarts-'));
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
    const known = table('aligned second', [4, 39]);
    const damaged = Buffer.from(known);
    damaged[damaged.length - 68] = 0;
    const id = 'id 2222222222222222222222222222222222222222';
    const checks = [
      [known, 'refs/heads/z', id, 'unreadable'],
      [known, 'refs/heads/zz', 'absent', 'unreadable'],
      [damaged, 'refs/heads/z', 'unreadable', id],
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

  Given(prefix + 'a ref block with layout {string} and restart offsets {string}', function (layout, offsets) {
    this.restartDir = temporaryDirectory();
    this.binary = compile(this.restartDir);
    this.bytes = table(layout, offsets === '' ? [] : offsets.split(',').map(Number));
  });

  Then(prefix + 'lookup of {string} reports {string}', function (name, expected) {
    expect(this.binary, this.bytes, name, expected);
  });

  After(function () {
    if (this.restartDir) fs.rmSync(this.restartDir, { recursive: true, force: true });
  });
}
