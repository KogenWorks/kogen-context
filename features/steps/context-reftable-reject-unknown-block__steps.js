const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32, deflateSync } = require('node:zlib');

const slug = 'context-reftable-reject-unknown-block';
const prefix = `${slug}: `;
const root = path.resolve(__dirname, '../..');
const driver = path.join(__dirname, `${slug}__driver`);
const olderRef = 'refs/heads/z';

function block(tag, record, base = 0) {
  const body = Buffer.concat([record, Buffer.from([0, 0, base + 4, 0, 1])]);
  const head = Buffer.from([tag.charCodeAt(0), 0, 0, 0]);
  head.writeUIntBE(base + head.length + body.length, 1, 3);
  return Buffer.concat([head, tag === 'g' ? deflateSync(body) : body]);
}

function key(name, kind) {
  return Buffer.concat([Buffer.from([0, (name.length << 3) | kind]), Buffer.from(name)]);
}

function table(name, oidByte, update, ending) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  header.writeBigUInt64BE(BigInt(update), 8);
  header.writeBigUInt64BE(BigInt(update), 16);
  const oid = Buffer.alloc(20, oidByte);
  const refs = block('r', Buffer.concat([key(name, 1), Buffer.from([0]), oid]), header.length);
  const boundary = header.length + refs.length;
  const footer = Buffer.alloc(68);
  header.copy(footer);
  let afterRefs;
  switch (ending) {
    case 'footer':
      afterRefs = Buffer.alloc(0);
      break;
    case 'i':
      afterRefs = block('i', Buffer.concat([key(name, 0), Buffer.from([0])]));
      footer.writeBigUInt64BE(BigInt(boundary), 24);
      break;
    case 'o':
      afterRefs = block('o', Buffer.concat([key(oid.subarray(0, 2), 1), Buffer.from([0])]));
      footer.writeBigUInt64BE((BigInt(boundary) << 5n) | 2n, 32);
      break;
    case 'g': {
      const reversed = Buffer.alloc(8);
      reversed.writeBigUInt64BE(0xffffffffffffffffn - BigInt(update));
      afterRefs = block('g', key(Buffer.concat([Buffer.from(`${name}\0`), reversed]), 0));
      footer.writeBigUInt64BE(BigInt(boundary), 48);
      break;
    }
    default:
      throw new Error(`Unknown fixture ending ${ending}`);
  }
  footer.writeUInt32BE(crc32(footer.subarray(0, 64)), 64);
  return { bytes: Buffer.concat([header, refs, afterRefs, footer]), first: header.length, boundary };
}

function compile(dir) {
  const main = path.join(dir, 'lookup.rs');
  const binary = path.join(dir, 'lookup');
  fs.copyFileSync(path.join(driver, 'lookup.rs'), main);
  const reader = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  const observer = fs.readFileSync(path.join(driver, 'observe.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable.rs'), `${reader}\n${observer}`);
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function fixture(dir, ending, oldName) {
  const stack = path.join(dir, 'reftable');
  fs.mkdirSync(stack, { recursive: true });
  fs.writeFileSync(path.join(stack, 'tables.list'), 'old.ref\nnew.ref\n');
  fs.writeFileSync(path.join(stack, 'old.ref'), table(oldName, 0x11, 1, 'footer').bytes);
  const newest = table('HEAD', 0x22, 2, ending);
  const file = path.join(stack, 'new.ref');
  fs.writeFileSync(file, newest.bytes);
  return { stack, file, newest };
}

function observe(binary, scope, state, name) {
  assert.ok(scope === 'stack' || scope === 'newer table');
  const args = scope === 'stack' ? ['stack', state.stack] : ['table', state.file];
  return execFileSync(binary, [...args, name], { encoding: 'utf8' });
}

function expect(actual, expected, label) {
  assert.equal(actual, `${expected}\n`, `${label}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
  try {
    const binary = compile(dir);
    const known = fixture(dir, 'g', olderRef);
    const present = observe(binary, 'newer table', known, 'HEAD');
    const absent = observe(binary, 'newer table', known, olderRef);
    const older = observe(binary, 'stack', known, olderRef);
    const badFooter = Buffer.from(known.newest.bytes);
    badFooter[badFooter.length - 68] = 'X'.charCodeAt(0);
    fs.writeFileSync(known.file, badFooter);
    const unreadableTable = observe(binary, 'newer table', known, olderRef);
    const unreadableStack = observe(binary, 'stack', known, olderRef);
    const headId = 'id 2222222222222222222222222222222222222222';
    const olderId = 'id 1111111111111111111111111111111111111111';
    if (mode === 'good') {
      expect(present, headId, 'present');
      expect(absent, 'absent', 'absent');
      expect(older, olderId, 'older stack value');
      expect(unreadableTable, 'unreadable', 'table with invalid footer');
      expect(unreadableStack, 'unreadable', 'stack with invalid footer');
      console.log('Accepted actual hit, miss, older stack value and unreadable outcomes');
    } else {
      assert.throws(() => expect(absent, headId, 'present'), assert.AssertionError);
      assert.throws(() => expect(present, 'absent', 'absent'), assert.AssertionError);
      assert.throws(() => expect(unreadableStack, olderId, 'older stack value'), assert.AssertionError);
      assert.throws(() => expect(absent, 'unreadable', 'table with invalid footer'), assert.AssertionError);
      assert.throws(() => expect(older, 'unreadable', 'stack with invalid footer'), assert.AssertionError);
      console.log('Rejected hit, miss, older stack value and unreadable mismatches');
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

  Given(prefix + 'a newer table with HEAD followed by {string} and an older table with {string}', function (ending, oldName) {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), `${slug}-`));
    this.binary = compile(this.dir);
    this.state = fixture(this.dir, ending, oldName);
  });

  When(prefix + 'the byte at the newer table\'s {string} is replaced with {string}', function (location, tag) {
    const { newest, file } = this.state;
    const offset = { 'first block': newest.first, 'section boundary': newest.boundary }[location];
    assert.ok(Number.isInteger(offset) && offset < newest.bytes.length - 68);
    const bytes = Buffer.from(newest.bytes);
    bytes[offset] = tag.charCodeAt(0);
    fs.writeFileSync(file, bytes);
  });

  Then(prefix + 'lookup of {string} in the {string} reports {string}', function (name, scope, expected) {
    expect(observe(this.binary, scope, this.state, name), expected, `${scope} lookup of ${name}`);
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
