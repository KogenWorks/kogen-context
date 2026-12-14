const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { crc32 } = require('node:zlib');

const prefix = 'context-reftable-reject-invalid-padding: ';
const root = path.resolve(__dirname, '../..');

function compile(dir) {
  const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable.rs'), `${source}
pub(super) fn observe(table: &[u8], name: &[u8]) -> String {
    match lookup(table, name) {
        None => "unreadable".into(),
        Some(None) => "absent".into(),
        Some(Some(Value::Id(id))) => format!("id {id}"),
        Some(Some(_)) => panic!("expected a direct ref record"),
    }
}
`);
  const main = path.join(dir, 'observe.rs');
  fs.writeFileSync(main, `#![allow(dead_code)]
const MAX_REF_HOPS: usize = 5;
mod reftable;
fn main() {
    let mut args = std::env::args_os().skip(1);
    let table = std::fs::read(args.next().unwrap()).unwrap();
    let name = args.next().unwrap();
    println!("{}", reftable::observe(&table, name.as_encoded_bytes()));
}
`);
  const binary = path.join(dir, 'observe');
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function block(name, idByte, headerSize) {
  const key = Buffer.from(name);
  const record = Buffer.concat([Buffer.from([0, (key.length << 3) | 1]), key, Buffer.from([0]), Buffer.alloc(20, idByte)]);
  const restarts = Buffer.from([0, 0, headerSize + 4, 0, 1]);
  const header = Buffer.from([0x72, 0, 0, 0]);
  header.writeUIntBE(headerSize + header.length + record.length + restarts.length, 1, 3);
  return Buffer.concat([header, record, restarts]);
}

function fixture(dir, layout, badFooter = false) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  header.writeUIntBE(64, 5, 3);
  header.writeBigUInt64BE(1n, 8);
  header.writeBigUInt64BE(1n, 16);
  const first = block('HEAD', 0x11, header.length);
  const padding = {
    'short of alignment': [0, 0, 0],
    'nonzero inside padding': [0, 0, 0x58, 0],
    'zero padding to footer': [0, 0, 0, 0],
    'zero padding to a second ref block': [0, 0, 0, 0],
  }[layout];
  const next = layout === 'zero padding to a second ref block' ? block('refs/heads/z', 0x22, 0) : Buffer.alloc(0);
  const trailing = Buffer.alloc(next.length ? 64 - next.length : 0);
  const footer = Buffer.alloc(68);
  header.copy(footer);
  if (badFooter) footer[0] = 0x58;
  footer.writeUInt32BE(crc32(footer.subarray(0, 64)), 64);
  const file = path.join(dir, 'table.ref');
  fs.writeFileSync(file, Buffer.concat([header, first, Buffer.from(padding), next, trailing, footer]));
  return file;
}

function expectLookup(binary, file, name, expected) {
  const actual = execFileSync(binary, [file, name], { encoding: 'utf8' });
  assert.equal(actual, `${expected}\n`, `lookup of ${name}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'reftable-padding-'));
  try {
    const binary = compile(dir);
    const cases = [
      ['zero padding to footer', false, 'refs/heads/z', 'absent', 'unreadable'],
      ['zero padding to a second ref block', false, 'refs/heads/z', 'id 2222222222222222222222222222222222222222', 'absent'],
      ['zero padding to a second ref block', false, 'refs/heads/zz', 'absent', 'id 2222222222222222222222222222222222222222'],
      ['zero padding to footer', true, 'refs/heads/z', 'unreadable', 'absent'],
    ];
    for (const [layout, badFooter, name, good, bad] of cases) {
      const file = fixture(dir, layout, badFooter);
      if (mode === 'good') expectLookup(binary, file, name, good);
      else assert.throws(() => expectLookup(binary, file, name, bad), assert.AssertionError);
    }
    console.log(mode === 'good' ? 'Accepted actual hit, miss and unreadable results' : 'Rejected mismatched hit, miss and unreadable results');
    if (mode === 'bad') process.exitCode = 1;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

if (require.main === module) {
  controls(process.argv[2]);
} else {
  const { Given, Then, After } = require('@cucumber/cucumber');
  Given(prefix + 'a reftable with {string}', function (layout) {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), 'reftable-padding-'));
    this.binary = compile(this.dir);
    this.file = fixture(this.dir, layout);
  });
  Then(prefix + 'lookup of {string} reports {string}', function (name, expected) {
    expectLookup(this.binary, this.file, name, expected);
  });
  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
