const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32, deflateSync } = require('node:zlib');

const slug = 'context-reftable-reject-unaligned-ref-block';
const prefix = `${slug}: `;
const root = path.resolve(__dirname, '../..');
const driver = path.join(__dirname, `${slug}__driver`);

function compile(dir) {
  const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  const observe = fs.readFileSync(path.join(driver, 'observe.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable.rs'), `${source}\n${observe}`);
  const main = path.join(dir, 'main.rs');
  fs.copyFileSync(path.join(driver, 'main.rs'), main);
  const binary = path.join(dir, 'lookup');
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function key(name, kind) {
  return Buffer.concat([Buffer.from([0, (name.length << 3) | kind]), Buffer.from(name)]);
}

function block(tag, record, headerSize = 0) {
  const body = Buffer.concat([record, Buffer.from([0, 0, headerSize + 4, 0, 1])]);
  const head = Buffer.from([tag.charCodeAt(0), 0, 0, 0]);
  head.writeUIntBE(headerSize + head.length + body.length, 1, 3);
  return Buffer.concat([head, tag === 'g' ? deflateSync(body) : body]);
}

function refBlock(name, idByte, headerSize) {
  const record = Buffer.concat([key(name, 1), Buffer.from([0]), Buffer.alloc(20, idByte)]);
  return block('r', record, headerSize);
}

function fixture(dir, ending, badFooter = false) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  header.writeUIntBE(64, 5, 3);
  header.writeBigUInt64BE(1n, 8);
  header.writeBigUInt64BE(1n, 16);
  const first = refBlock('HEAD', 0x11, header.length);
  const boundary = header.length + first.length;
  const footer = Buffer.alloc(68);
  header.copy(footer);
  let after;
  switch (ending) {
    case 'unaligned second ref':
    case 'zero-padded second ref': {
      const second = refBlock('refs/heads/z', 0x22, 0);
      const padding = ending === 'zero-padded second ref' ? 64 - boundary : 0;
      after = Buffer.concat([Buffer.alloc(padding), second, Buffer.alloc(64 - second.length)]);
      break;
    }
    case 'footer':
      after = Buffer.alloc(0);
      break;
    case 'i':
      after = block('i', Buffer.concat([key('HEAD', 0), Buffer.from([0])]));
      footer.writeBigUInt64BE(BigInt(boundary), 24);
      break;
    case 'o':
      after = block('o', Buffer.concat([key(Buffer.alloc(2, 0x11), 1), Buffer.from([0])]));
      footer.writeBigUInt64BE((BigInt(boundary) << 5n) | 2n, 32);
      break;
    case 'g': {
      const reversed = Buffer.alloc(8);
      reversed.writeBigUInt64BE(0xfffffffffffffffen);
      after = block('g', key(Buffer.concat([Buffer.from('HEAD\0'), reversed]), 0));
      footer.writeBigUInt64BE(BigInt(boundary), 48);
      break;
    }
    default:
      throw new Error(`Unknown table ending: ${ending}`);
  }
  if (badFooter) footer[0] = 0x58;
  footer.writeUInt32BE(crc32(footer.subarray(0, 64)), 64);
  const file = path.join(dir, 'table.ref');
  fs.writeFileSync(file, Buffer.concat([header, first, after, footer]));
  return file;
}

function expectLookup(binary, file, name, expected) {
  const actual = execFileSync(binary, [file, name], { encoding: 'utf8' });
  assert.equal(actual, `${expected}\n`, `lookup of ${name}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function tempDir() {
  return fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const bad = mode === 'bad';
  const dir = tempDir();
  try {
    const binary = compile(dir);
    function check(ending, badFooter, name, expected) {
      const file = fixture(dir, ending, badFooter);
      const observe = () => expectLookup(binary, file, name, expected);
      if (bad) assert.throws(observe, assert.AssertionError);
      else observe();
    }
    check('zero-padded second ref', !bad, 'refs/heads/z', 'unreadable');
    check('zero-padded second ref', bad, 'refs/heads/z', 'id 2222222222222222222222222222222222222222');
    for (const ending of ['footer', 'i', 'o', 'g']) {
      check(ending, bad, 'refs/heads/z', 'absent');
      check(ending, bad, 'HEAD', 'id 1111111111111111111111111111111111111111');
    }
    console.log(bad ? 'Rejected mismatched lookup results' : 'Accepted actual unreadable, hit and miss results');
    if (bad) process.exitCode = 1;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

if (require.main === module) {
  controls(process.argv[2]);
} else {
  const { Given, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'a reftable with {string} at the first ref block boundary', function (ending) {
    this.dir = tempDir();
    this.file = fixture(this.dir, ending);
    this.binary = compile(this.dir);
  });

  Then(prefix + 'lookup of {string} reports {string}', function (name, expected) {
    expectLookup(this.binary, this.file, name, expected);
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
