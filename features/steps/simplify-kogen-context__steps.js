const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const prefix = 'simplify-kogen-context: ';
const root = path.resolve(__dirname, '../..');

const REMOVED_TESTS = [
  'index::git::reftable::tests::lookup_rejects_empty_ref_blocks',
  'index::git::reftable::tests::lookup_validates_restart_offsets',
  'index::git::reftable::tests::lookup_validates_update_indices',
  'index::git::reftable::tests::lookup_stops_before_later_invalid_record',
  'index::git::reftable::tests::lookup_rejects_empty_name',
  'index::git::reftable::tests::lookup_rejects_empty_symbolic_target',
  'index::git::reftable::tests::lookup_rejects_unaligned_second_ref_block',
  'index::git::reftable::tests::lookup_rejects_invalid_aligned_padding',
  'index::git::reftable::tests::lookup_rejects_unknown_block_after_refs',
  'index::git::reftable::tests::lookup_rejects_mismatched_footer_headers',
];

const KEPT_TESTS = [
  'index::git::reftable::tests::lookup_accepts_table_without_ref_blocks',
  'index::git::reftable::tests::lookup_accepts_multiple_and_zero_restarts',
  'index::git::reftable::tests::lookup_accepts_unpadded_end_of_ref_section',
  'index::git::reftable::tests::lookup_accepts_zero_aligned_padding',
];

function compile(dir) {
  const source = fs.readFileSync(path.join(root, 'src/index/reftable.rs'), 'utf8');
  fs.writeFileSync(path.join(dir, 'reftable.rs'), `${source}
pub(super) fn observe_lookup(table: &[u8], name: &[u8]) -> String {
    match lookup(table, name) {
        None => "unreadable".into(),
        Some(None) => "absent".into(),
        Some(Some(Value::Deleted)) => "deleted".into(),
        Some(Some(Value::Id(id))) => format!("id {id}"),
        Some(Some(Value::Symbolic(target))) => format!("symbolic {:?}", String::from_utf8_lossy(&target)),
    }
}
`);
  const main = path.join(dir, 'observe.rs');
  fs.writeFileSync(main, `#![allow(dead_code)]
const MAX_REF_HOPS: usize = 5;
mod reftable;
fn main() {
    let mut args = std::env::args_os().skip(1);
    let mode = args.next().unwrap();
    if mode == "lookup" {
        let table = std::fs::read(args.next().unwrap()).unwrap();
        let name = args.next().unwrap();
        println!("{}", reftable::observe_lookup(&table, name.as_encoded_bytes()));
    } else if mode == "head" {
        let git_dir = std::path::PathBuf::from(args.next().unwrap());
        match reftable::head(&git_dir, &git_dir) {
            Some(id) => println!("{id}"),
            None => println!("unresolved"),
        }
    } else {
        panic!("unknown mode");
    }
}
`);
  const binary = path.join(dir, 'observe');
  execFileSync('rustc', ['--edition=2024', main, '-o', binary], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  return binary;
}

function alignedTable(padding, second) {
  const header = Buffer.alloc(24);
  header.write('REFT');
  header[4] = 1;
  header[7] = 64;
  const parts = [
    header,
    Buffer.from([0x72, 0, 0, 60, 0, 33, 0x48, 0x45, 0x41, 0x44, 0]),
    Buffer.alloc(20, 0x11),
    Buffer.from([0, 0, 28, 0, 1]),
    Buffer.from(padding),
  ];
  if (second) {
    parts.push(
      Buffer.from([0x72, 0, 0, 44, 0, 97]),
      Buffer.from('refs/heads/z'),
      Buffer.from([0]),
      Buffer.alloc(20, 0x22),
      Buffer.from([0, 0, 4, 0, 1]),
      Buffer.alloc(20, 0),
    );
  }
  parts.push(Buffer.from(header), Buffer.alloc(44));
  return Buffer.concat(parts);
}

function fixtureBytes(layout) {
  switch (layout) {
    case 'empty first ref block': {
      const header = Buffer.alloc(24);
      header.write('REFT');
      header[4] = 1;
      return Buffer.concat([header, Buffer.from([0x72, 0, 0, 30, 0, 0]), header, Buffer.alloc(44)]);
    }
    case 'corrupt restart offset': {
      const buf = alignedTable([], false);
      buf[55] = 0;
      buf[56] = 0;
      buf[57] = 10;
      return buf;
    }
    case 'inverted update-index bounds': {
      const buf = alignedTable([], false);
      buf.writeBigUInt64BE(256n, 8);
      buf.writeBigUInt64BE(255n, 16);
      buf.copy(buf, buf.length - 68, 0, 24);
      return buf;
    }
    case 'update-index delta above max': {
      const buf = alignedTable([], false);
      buf.writeBigUInt64BE(255n, 8);
      buf.writeBigUInt64BE(257n, 16);
      buf[34] = 3;
      buf.copy(buf, buf.length - 68, 0, 24);
      return buf;
    }
    case 'mismatched footer header': {
      const buf = alignedTable([], false);
      buf[buf.length - 68] ^= 1;
      return buf;
    }
    case 'empty ref name': {
      const header = Buffer.alloc(24);
      header.write('REFT');
      header[4] = 1;
      return Buffer.concat([header, Buffer.from([0x72, 0, 0, 33, 0, 0, 0, 0, 0]), header, Buffer.alloc(44)]);
    }
    case 'empty symbolic target': {
      const header = Buffer.alloc(24);
      header.write('REFT');
      header[4] = 1;
      return Buffer.concat([header, Buffer.from([0x72, 0, 0, 38, 0, 35, 0x48, 0x45, 0x41, 0x44, 0, 0, 0, 0]), header, Buffer.alloc(44)]);
    }
    case 'unaligned second ref block':
      return alignedTable([], true);
    case 'nonzero aligned padding':
      return alignedTable([0, 0, 0x58, 0], false);
    case 'short aligned padding':
      return alignedTable([0, 0, 0], false);
    case 'unknown block after refs': {
      const header = Buffer.alloc(24);
      header.write('REFT');
      header[4] = 1;
      return Buffer.concat([
        header,
        Buffer.from([0x72, 0, 0, 37, 0, 32, 0x48, 0x45, 0x41, 0x44, 0, 0, 0, 0x58]),
        header,
        Buffer.alloc(44),
      ]);
    }
    case 'bad magic': {
      const buf = alignedTable([], false);
      buf.write('XXXX', 0);
      return buf;
    }
    case 'valid aligned':
      return alignedTable([0, 0, 0, 0], true);
    default:
      assert.fail(`unknown fixture layout: ${layout}`);
  }
}

function expectLookup(dir, binary, layout, name, expected) {
  const file = path.join(dir, 'table.ref');
  fs.writeFileSync(file, fixtureBytes(layout));
  const actual = execFileSync(binary, ['lookup', file, name], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  assert.equal(actual, `${expected}\n`, `layout ${layout}, lookup of ${name}: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function listReftableTests() {
  const args = ['test', '--locked', '--offline', '--bin', 'kogen-context', 'index::git::reftable::tests::', '--', '--list'];
  const out = execFileSync('cargo', args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  const names = new Set();
  for (const line of out.split(/\r?\n/)) {
    const m = /^(index::git::reftable::tests::\S+): test$/.exec(line);
    if (m) names.add(m[1]);
  }
  return { cmd: `cargo ${args.join(' ')}`, names };
}

function runKeptTests(listed) {
  for (const name of KEPT_TESTS) {
    assert.ok(listed.names.has(name), `required test ${name} is absent from ${listed.cmd}`);
  }
  const args = ['test', '--locked', '--offline', '--bin', 'kogen-context', 'index::git::reftable::tests::'];
  const cmd = `cargo ${args.join(' ')}`;
  const out = execFileSync('cargo', args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  for (const name of KEPT_TESTS) {
    assert.ok(out.includes(`test ${name} ... ok`), `required test ${name} did not pass in ${cmd}; output: ${out}`);
  }
}

function checkRealGitHead(dir, binary) {
  const repo = path.join(dir, 'repo');
  fs.mkdirSync(repo, { recursive: true });
  const env = Object.fromEntries(Object.entries(process.env).filter(([k]) => !k.startsWith('GIT_')));
  Object.assign(env, {
    GIT_CONFIG_NOSYSTEM: '1',
    GIT_CONFIG_GLOBAL: '/dev/null',
    GIT_AUTHOR_NAME: 'Fixture',
    GIT_AUTHOR_EMAIL: 'fixture@example.invalid',
    GIT_COMMITTER_NAME: 'Fixture',
    GIT_COMMITTER_EMAIL: 'fixture@example.invalid',
  });
  const git = (args) => execFileSync('git', ['-C', repo, ...args], { env, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  git(['init', '-q', '--ref-format=reftable']);
  git(['commit', '-q', '--allow-empty', '-m', 'one']);
  const expected = git(['rev-parse', 'HEAD']);
  const actual = execFileSync(binary, ['head', path.join(repo, '.git')], { env: { ...process.env, PATH: '' }, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  assert.equal(actual, `${expected}\n`, `real Git reftable HEAD: got ${JSON.stringify(actual)}, want ${JSON.stringify(`${expected}\n`)}`);
}

function controls(mode) {
  assert.ok(mode === 'good' || mode === 'bad');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'simplify-kogen-context-'));
  try {
    const binary = compile(dir);
    const cases = [
      ['valid aligned', 'HEAD', 'id 1111111111111111111111111111111111111111', 'unreadable'],
      ['valid aligned', 'refs/heads/z', 'id 2222222222222222222222222222222222222222', 'absent'],
      ['valid aligned', 'refs/heads/zz', 'absent', 'unreadable'],
      ['bad magic', 'HEAD', 'unreadable', 'absent'],
    ];
    for (const [layout, name, good, bad] of cases) {
      if (mode === 'good') expectLookup(dir, binary, layout, name, good);
      else assert.throws(() => expectLookup(dir, binary, layout, name, bad), assert.AssertionError);
    }
    const listed = listReftableTests();
    if (mode === 'good') {
      runKeptTests(listed);
      console.log('Accepted actual lookup and unit-test results');
    } else {
      assert.throws(() => runKeptTests({ cmd: listed.cmd, names: new Set() }), assert.AssertionError);
      console.log('Rejected mismatched lookup and unit-test results');
      process.exitCode = 1;
    }
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

if (require.main === module) {
  controls(process.argv[2]);
} else {
  const { Given, Then, After } = require('@cucumber/cucumber');

  Given(prefix + 'the reftable lookup observer is compiled', { timeout: 60000 }, function () {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), 'simplify-kogen-context-'));
    this.binary = compile(this.dir);
  });

  Then(prefix + 'lookup of {string} on {string} reports {string}', function (name, layout, expected) {
    expectLookup(this.dir, this.binary, layout, name, expected);
  });

  Then(prefix + 'a real Git reftable checkout resolves HEAD without Git', { timeout: 60000 }, function () {
    checkRealGitHead(this.dir, this.binary);
  });

  Given(prefix + 'the reftable unit test list from cargo test', { timeout: 60000 }, function () {
    this.listed = listReftableTests();
  });

  Then(prefix + 'the 10 removed guard unit tests are absent', function () {
    const stillPresent = REMOVED_TESTS.filter((name) => this.listed.names.has(name));
    assert.deepEqual(
      stillPresent,
      [],
      `removed unit tests still present in ${this.listed.cmd}: ${stillPresent.join(', ')}`,
    );
  });

  Then(prefix + 'the 4 valid-table unit tests are present and pass', { timeout: 60000 }, function () {
    runKeptTests(this.listed);
  });

  After(function () {
    if (this.dir) fs.rmSync(this.dir, { recursive: true, force: true });
  });
}
