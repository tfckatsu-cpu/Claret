const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

test('static LuaPlus modulo guard rejects expressions but accepts literal percent characters', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'claret-dialect-'));
  try {
    const repo = path.join(root, 'repo');
    const tests = path.join(repo, 'Tests');
    fs.mkdirSync(tests, { recursive: true });
    for (const file of ['check-core.cjs', 'manifest-ui-only.cjs', 'claret-release-dependencies.lua']) {
      fs.copyFileSync(path.join(__dirname, file), path.join(tests, file));
    }
    fs.cpSync(path.join(__dirname, 'node_modules'), path.join(tests, 'node_modules'), { recursive: true });
    for (const target of ['repo', 'live']) {
      const mods = path.join(target === 'repo' ? repo : root, 'mods');
      fs.cpSync(path.join(__dirname, '..', 'mods'), mods, { recursive: true });
      const witness = path.join(mods, 'ClaretHotbuild', 'modules', 'test-modulo.lua');
      const run = () => spawnSync(process.execPath, ['Tests/check-core.cjs', '--target', target,
        '--only', 'claret-release-dependencies.lua', '--quiet'], { cwd: repo, encoding: 'utf8' });
      const healthy = "local title = '%d:%02d' -- 61 % 60 is NOT LuaPlus\nlocal rest = math.mod(61, 60)";
      fs.writeFileSync(witness, healthy);
      const accepted = run();
      assert.equal(accepted.error, undefined);
      assert.equal(accepted.status, 0, accepted.stderr);
      fs.writeFileSync(witness, healthy.replace('math.mod(61, 60)', '61 % 60'));
      try {
        const rejected = run();
        assert.equal(rejected.error, undefined);
        assert.equal(rejected.status, 1, `${target} modulo expression must fail`);
        assert.match(rejected.stderr, /test-modulo\.lua: FAF LuaPlus does not support the % modulo operator/);
      } finally {
        fs.unlinkSync(witness);
      }
    }
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});
