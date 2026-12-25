'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const EXPECTED_PROJECT_YAML = Buffer.from(
  'dmVyc2lvbjogMQpjb21tYW5kczoKICBzZXR1cDogW10KICBmaXg6CiAgICAtIGNhcmdvIGZtdCAtLWFsbAogIGNoZWNrczoKICAgIC0ge25hbWU6IGZvcm1hdCwgcnVuOiAnY2FyZ28gZm10IC0tYWxsIC0tY2hlY2snfQogICAgLSB7bmFtZTogY2xpcHB5LCBydW46ICdjYXJnbyBjbGlwcHkgLS1sb2NrZWQgLS1vZmZsaW5lIC0tYWxsLXRhcmdldHMgLS0gLUQgd2FybmluZ3MnfQogICAgLSB7bmFtZTogdGVzdCwgcnVuOiAnY2FyZ28gdGVzdCAtLWxvY2tlZCAtLW9mZmxpbmUnfQogICAgLSB7bmFtZTogYnVpbGQsIHJ1bjogJ2NhcmdvIGJ1aWxkIC0tbG9ja2VkIC0tb2ZmbGluZSd9CiAgICAtIHtuYW1lOiBzcGVjLCBydW46ICdzaCBzcGVjL2NoZWNrLnNoJ30KICBhY2NlcHRhbmNlOgogICAgcnVuOiAnTk9ERV9QQVRIPSIkS09HRU5fQ1VDVU1CRVIiICIkS09HRU5fTk9ERSIgIiRLT0dFTl9DVUNVTUJFUi9AY3VjdW1iZXIvY3VjdW1iZXIvYmluL2N1Y3VtYmVyLmpzIiAtLXN0cmljdCAtLXJlcXVpcmUgJydmZWF0dXJlcy9zdGVwcy8qLmpzJycgLS1mb3JtYXQgIm1lc3NhZ2U6JEtPR0VOX0FDQ0VQVEFOQ0VfUkVQT1JUIiAiJEtPR0VOX0FDQ0VQVEFOQ0VfRkVBVFVSRVMiJwogICAgc3RlcHNfZGlyOiBmZWF0dXJlcy9zdGVwcwpwcm90ZWN0OgogIC0gcnVzdC10b29sY2hhaW4udG9tbAo=',
  'base64'
).toString('utf8');

const EXPECTED_SPEC_CHECK_LINE = "    - {name: spec, run: 'sh spec/check.sh'}";

const EXPECTED_PROSE_FILES = [
  'spec/prose/cli-and-request.md',
  'spec/prose/search-and-read.md',
  'spec/prose/index-and-cache.md',
];

const EXPECTED_FEATURE_COUNTS = [
  ['spec/features/cli-and-request.feature', 7],
  ['spec/features/search-and-read.feature', 10],
  ['spec/features/index-and-cache.feature', 8],
];

function assertProjectYamlUpdated(yamlText) {
  assert.equal(typeof yamlText, 'string', 'expected .kogen/project.yaml content');
  assert.ok(
    yamlText.includes(EXPECTED_SPEC_CHECK_LINE),
    '.kogen/project.yaml must register the spec check running sh spec/check.sh'
  );
  assert.equal(
    yamlText,
    EXPECTED_PROJECT_YAML,
    '.kogen/project.yaml must keep every existing line byte for byte and insert only the spec check directly after build'
  );
}

function assertReadmeExplainsSpec(readmeText) {
  assert.equal(typeof readmeText, 'string', 'spec/README.md must exist');
  for (const needle of [
    'sh spec/check.sh',
    'tests/lifecycle.rs',
    '.kogen/models/quint-spec-replay-overhaul/model.qnt',
    'cargo test',
    'quint',
  ]) {
    assert.ok(
      readmeText.includes(needle),
      `spec/README.md must mention ${needle}`
    );
  }
}

function countScenarios(featureText) {
  const matches = featureText.match(/^\s*Scenario(?: Outline)?:/gm);
  return matches ? matches.length : 0;
}

function assertSpecExecution(obs) {
  assert.equal(
    obs.runResult && obs.runResult.status,
    0,
    `test -x spec/check.sh && sh spec/check.sh failed (status ${obs.runResult && obs.runResult.status}):\n${obs.runResult && obs.runResult.stdout}\n${obs.runResult && obs.runResult.stderr}`
  );
  assert.equal(obs.checkExecutable, true, 'spec/check.sh must be executable');
}

function assertSpecLayout(files) {
  assert.ok(files['spec/runner.rs'] && files['spec/runner.rs'].length > 0, 'spec/runner.rs must exist and be non-empty');
  for (const rel of EXPECTED_PROSE_FILES) {
    assert.ok(files[rel] && files[rel].trim().length > 0, `${rel} must exist and be non-empty`);
  }
  let total = 0;
  for (const [rel, expectedCount] of EXPECTED_FEATURE_COUNTS) {
    assert.equal(typeof files[rel], 'string', `${rel} must exist`);
    const actual = countScenarios(files[rel]);
    assert.equal(actual, expectedCount, `${rel}: expected ${expectedCount} scenarios, got ${actual}`);
    total += actual;
  }
  assert.equal(total, 25, `expected 25 total scenarios, got ${total}`);
}

function assertStrictFailures(results) {
  assert.ok(Array.isArray(results) && results.length === 4, 'expected 4 strict-failure checks');
  for (const item of results) {
    assert.notEqual(
      item.status,
      0,
      `expected spec/check.sh to fail (non-zero exit) for ${item.name}, got exit 0`
    );
  }
}

function buildInvalidMutations(featureText) {
  const firstStepMatch = featureText.match(/^\s*(?:Given|When)\s+.+$/m);
  const sampleStep = firstStepMatch ? firstStepMatch[0].trim() : 'Given a valid precondition';
  const scenarioLineMatch = featureText.match(/^\s*Scenario(?: Outline)?:.*$/m);
  const withUnexpectedBeforeStep = scenarioLineMatch
    ? featureText.replace(scenarioLineMatch[0], scenarioLineMatch[0] + '\n    unexpected line before first step')
    : 'Feature: Stub\n  Scenario: S1\n    unexpected line before first step\n    Then ok\n';
  return [
    {
      name: 'unexpected-before-feature',
      content: 'unexpected line before feature\n' + featureText,
    },
    {
      name: 'unexpected-before-step',
      content: withUnexpectedBeforeStep,
    },
    {
      name: 'missing-then',
      content: featureText.trimEnd() + `\n\n  Scenario: Missing then step\n    ${sampleStep}\n`,
    },
    {
      name: 'unbound-step',
      content: featureText.trimEnd() + '\n\n  Scenario: Unbound step\n    Then living-spec-checked-by-every-build unbound step that does not exist\n',
    },
  ];
}

if (require.main === module) {
  const mode = process.argv[2];
  const goodReadme = 'Maps kogen-context, spec/ layout, and sh spec/check.sh. No separate Quint model runs because tests/lifecycle.rs replays .kogen/models/quint-spec-replay-overhaul/model.qnt during cargo test without requiring quint.';
  const makeFeature = (n) => 'Feature: Demo\n' + Array.from({ length: n }, (_, i) => `  Scenario: S${i + 1}\n    Then ok\n`).join('');
  const goodFiles = {
    'spec/runner.rs': 'fn main() {}\n',
    'spec/prose/cli-and-request.md': '# CLI\n',
    'spec/prose/search-and-read.md': '# Search\n',
    'spec/prose/index-and-cache.md': '# Index\n',
    'spec/features/cli-and-request.feature': makeFeature(7),
    'spec/features/search-and-read.feature': makeFeature(10),
    'spec/features/index-and-cache.feature': makeFeature(8),
  };
  const goodExec = {
    checkExecutable: true,
    runResult: { status: 0, stdout: 'ok\n', stderr: '' },
  };
  const goodStrict = [
    { name: 'unexpected-before-feature', status: 1 },
    { name: 'unexpected-before-step', status: 1 },
    { name: 'missing-then', status: 1 },
    { name: 'unbound-step', status: 1 },
  ];
  if (mode === 'good') {
    assertProjectYamlUpdated(EXPECTED_PROJECT_YAML);
    assertReadmeExplainsSpec(goodReadme);
    assertSpecExecution(goodExec);
    assertSpecLayout(goodFiles);
    assertStrictFailures(goodStrict);
    console.log('living-spec observers accepted valid inputs');
  } else if (mode === 'bad') {
    assert.throws(() => assertProjectYamlUpdated(EXPECTED_PROJECT_YAML.replace(EXPECTED_SPEC_CHECK_LINE + '\n', '')), { name: 'AssertionError' });
    assert.throws(() => assertProjectYamlUpdated(EXPECTED_PROJECT_YAML + '# extra\n'), { name: 'AssertionError' });
    assert.throws(() => assertReadmeExplainsSpec('sh spec/check.sh'), { name: 'AssertionError' });
    assert.throws(() => assertSpecExecution({ ...goodExec, checkExecutable: false }), { name: 'AssertionError' });
    assert.throws(() => assertSpecExecution({ ...goodExec, runResult: { status: 1, stdout: '', stderr: 'fail' } }), { name: 'AssertionError' });
    assert.throws(() => assertSpecLayout({ ...goodFiles, 'spec/features/cli-and-request.feature': makeFeature(6) }), { name: 'AssertionError' });
    assert.throws(() => assertStrictFailures([goodStrict[0], { name: 'unexpected-before-step', status: 0 }, goodStrict[2], goodStrict[3]]), { name: 'AssertionError' });
    console.log('living-spec observers rejected invalid inputs');
    process.exitCode = 1;
  } else {
    throw new Error('expected observer control good or bad');
  }
} else {
  const { When, Then } = require('@cucumber/cucumber');
  const prefix = 'living-spec-checked-by-every-build: ';
  const repo = path.resolve(__dirname, '..', '..');

  function readOptional(rel) {
    const full = path.join(repo, rel);
    if (!fs.existsSync(full)) return null;
    return fs.readFileSync(full, 'utf8');
  }

  When(prefix + 'the project configuration and living spec README are read', function () {
    this.projectYaml = readOptional('.kogen/project.yaml');
    this.specReadme = readOptional('spec/README.md');
  });

  Then(prefix + 'the project configuration inserts the spec check directly after the build check', function () {
    assertProjectYamlUpdated(this.projectYaml);
  });

  Then(prefix + 'the living spec README explains why the check runs no separate Quint model', function () {
    assertReadmeExplainsSpec(this.specReadme);
  });

  When(prefix + 'the living spec script is checked and executed offline', { timeout: 115000 }, function () {
    const checkPath = path.join(repo, 'spec/check.sh');
    let checkExecutable = false;
    try {
      fs.accessSync(checkPath, fs.constants.X_OK);
      checkExecutable = true;
    } catch {
      checkExecutable = false;
    }
    const runResult = spawnSync('sh', ['-c', 'test -x spec/check.sh && sh spec/check.sh'], {
      cwd: repo,
      encoding: 'utf8',
      timeout: 110000,
    });
    if (runResult.error) throw runResult.error;
    this.execObs = { checkExecutable, runResult };
    const files = {};
    for (const rel of ['spec/runner.rs', ...EXPECTED_PROSE_FILES, ...EXPECTED_FEATURE_COUNTS.map(([p]) => p)]) {
      files[rel] = readOptional(rel);
    }
    this.specFiles = files;
  });

  Then(prefix + 'the spec check script is executable and passes all 25 scenarios', function () {
    assertSpecExecution(this.execObs);
  });

  Then(prefix + 'the living spec contains the expected prose, feature, and runner files', function () {
    assertSpecLayout(this.specFiles);
  });

  When(prefix + 'the living spec runner is tested against invalid feature files', { timeout: 115000 }, function () {
    const tmpRepo = fs.mkdtempSync(path.join(os.tmpdir(), 'kogen-living-spec-strict-'));
    try {
      for (const entry of ['Cargo.toml', 'Cargo.lock', 'src', 'tests', 'contract', 'rust-toolchain.toml', 'target']) {
        const srcPath = path.join(repo, entry);
        if (fs.existsSync(srcPath)) {
          fs.symlinkSync(srcPath, path.join(tmpRepo, entry));
        }
      }
      const specSrc = path.join(repo, 'spec');
      const specDst = path.join(tmpRepo, 'spec');
      if (fs.existsSync(specSrc)) {
        fs.cpSync(specSrc, specDst, { recursive: true });
      } else {
        fs.mkdirSync(path.join(specDst, 'features'), { recursive: true });
        fs.writeFileSync(path.join(specDst, 'check.sh'), '#!/bin/sh\nexit 0\n', { mode: 0o755 });
        fs.writeFileSync(
          path.join(specDst, 'features', 'cli-and-request.feature'),
          'Feature: Stub\n  Scenario: S1\n    Given stub\n    Then stub\n'
        );
      }
      const featurePath = path.join(specDst, 'features', 'cli-and-request.feature');
      const originalFeature = fs.existsSync(featurePath)
        ? fs.readFileSync(featurePath, 'utf8')
        : 'Feature: Stub\n  Scenario: S1\n    Given stub\n    Then stub\n';
      const results = [];
      for (const mutation of buildInvalidMutations(originalFeature)) {
        fs.writeFileSync(featurePath, mutation.content);
        const res = spawnSync('sh', ['spec/check.sh'], {
          cwd: tmpRepo,
          encoding: 'utf8',
          timeout: 30000,
        });
        if (res.error) throw res.error;
        results.push({ name: mutation.name, status: res.status });
      }
      this.strictResults = results;
    } finally {
      fs.rmSync(tmpRepo, { recursive: true, force: true });
    }
  });

  Then(prefix + 'every invalid feature mutation fails with a non-zero exit status', function () {
    assertStrictFailures(this.strictResults);
  });
}
