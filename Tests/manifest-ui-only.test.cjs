const assert = require('node:assert/strict');
const { test } = require('node:test');
const parser = require('./node_modules/luaparse');
const { checkUiOnly } = require('./manifest-ui-only.cjs');

const valid = [
  'ui_only = true',
  'ui_only, name = true, "Claret"',
  'name, ui_only = "Claret", true',
  'ui_only = ((true))',
  'ui_only = true; description = [[Русский ui_only = false]] -- ui_only = false',
  'ui_only = true; metadata = { ui_only = false }; metadata.ui_only = false',
  'ui_only = true; metadata = { ["ui_only"] = false }; metadata["ui_only"] = false',
  'ui_only = true; do local ui_only = false; ui_only = false end',
  'ui_only = true; local ui_only = false; ui_only = false',
  'ui_only = true; function helper(ui_only) ui_only = false; return ui_only end',
  'ui_only = true; _G.other = false; getfenv()["other"] = false; rawset(_G, "name", "Claret")',
  'ui_only = true; local _G = {}; _G.ui_only = false',
  'ui_only = true; local t = {}; rawset(t, "ui_only", false)',
  'ui_only = true; _G[1] = false; rawset(_G, true, "unrelated")',
  'ui_only = true; _G._G.other = false; _G.rawset(_G, "other", false)',
  'ui_only = true; local getfenv, setfenv = function() return {} end, function() end; getfenv().ui_only = false; setfenv()',
  'ui_only = true; metadata = { getfenv = function() return {} end }; local fn = metadata.getfenv; fn().ui_only = false',
  'ui_only = true; if condition then return end',
];
const invalid = [
  'name = "Claret"',
  '-- ui_only = true\ndescription = [[ui_only = true]]',
  'ui_only = false',
  'ui_only = "true"',
  'ui_only = 1',
  'ui_only = nil',
  'ui_only = not false',
  'ui_only = true and true',
  'ui_only = flag',
  'ui_only = getFlag()',
  'name, ui_only = true',
  'name, ui_only = true, false',
  'local ui_only = true',
  'local ui_only; ui_only = true',
  'if enabled then ui_only = true end',
  'function later() ui_only = true end',
  'do ui_only = true end',
  'ui_only = true; ui_only = false',
  'ui_only = true; ui_only = true',
  'ui_only = false; ui_only = true',
  'ui_only, ui_only = true, false',
  'ui_only = true; if cond then ui_only = false end',
  'ui_only = true; do ui_only = false end',
  'ui_only = true; function later() ui_only = false end',
  'ui_only = true; function ui_only() end',
  'ui_only = true; _G.ui_only = false',
  'ui_only = true; _G["ui_only"] = false',
  String.raw`ui_only = true; _G["\117i_only"] = false`,
  'ui_only = true; _G[key] = false',
  'ui_only = true; getfenv().ui_only = false',
  'ui_only = true; getfenv()["ui_only"] = false',
  'ui_only = true; function _G.ui_only() end',
  'ui_only = true; rawset(_G, "ui_only", false)',
  'ui_only = true; rawset(getfenv(), key, false)',
  'ui_only = true; local alias = _G; alias.ui_only = false',
  'ui_only = true; local alias = getfenv(); alias.ui_only = false',
  'ui_only = true; setfenv(1, {})',
  'ui_only = true; local envOf = getfenv; envOf().ui_only = false',
  'ui_only = true; _G._G.ui_only = false',
  'ui_only = true; local alias = getfenv()._G; alias.ui_only = false',
  'ui_only = true; _G.setfenv(1, {ui_only = false})',
  'ui_only = true; local sf = setfenv; sf(1, {ui_only = false})',
  'ui_only = true; local envOf = _G["getfenv"]; envOf().ui_only = false',
  'ui_only = true; _G["getfenv"]().ui_only = false',
  'ui_only = true; _G["rawset"](_G._G, "ui_only", false)',
  'if enabled then return end; ui_only = true',
];
for (const source of valid) {
  test(`accepts: ${source}`, () => checkUiOnly('mod_info.lua', source, parser));
}
for (const source of invalid) {
  test(`rejects: ${source}`, () =>
    assert.throws(() => checkUiOnly('mod_info.lua', source, parser), /mod_info\.lua:\d+: ui_only must be/));
}

// Wire the declaration check into the real CLI on both tree selections.
// Tiny synthetic trees are intentionally incomplete: only the precise manifest
// error is accepted, not a later unrelated failure or a missing dependency.
test('focused CLI rejects every shipped manifest in both targets', () => {
  const fs = require('node:fs');
  const os = require('node:os');
  const path = require('node:path');
  const { spawnSync } = require('node:child_process');
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'claret-manifest-'));
  try {
    const repo = path.join(root, 'repo');
    const tests = path.join(repo, 'Tests');
    fs.mkdirSync(tests, { recursive: true });
    for (const file of ['check-core.cjs', 'manifest-ui-only.cjs']) {
      fs.copyFileSync(path.join(__dirname, file), path.join(tests, file));
    }
    fs.cpSync(path.join(__dirname, 'node_modules'), path.join(tests, 'node_modules'), { recursive: true });
    fs.writeFileSync(path.join(tests, 'fixture.lua'), '-- Never execute this fixture.\n');
    const mods = ['ClaretCore', 'ClaretHotbuild', 'ClaretUI', 'ClaretCinema', 'ClaretQoL', 'ClaretHardcore'];
    for (const target of ['repo', 'live']) {
      const folders = path.join(target === 'repo' ? repo : root, 'mods');
      for (const mod of mods) {
        const folder = path.join(folders, mod);
        fs.mkdirSync(folder, { recursive: true });
        fs.writeFileSync(path.join(folder, 'mod_info.lua'), 'ui_only = true\n');
      }
      for (const mod of mods) {
        const file = path.join(folders, mod, 'mod_info.lua');
        fs.writeFileSync(file, 'ui_only = true; ui_only = false\n');
        try {
          const result = spawnSync(process.execPath, ['Tests/check-core.cjs',
            '--target', target, '--only', 'fixture.lua'], { cwd: repo, encoding: 'utf8' });
          assert.equal(result.error, undefined, `${target} ${mod}: start checker`);
          assert.equal(result.status, 1, `${target} ${mod}: reject unsafe manifest`);
          assert.match(result.stderr, new RegExp(`${mod}[\\\\/]mod_info\\.lua:1: ui_only must be`));
        } finally {
          fs.writeFileSync(file, 'ui_only = true\n');
        }
      }
    }
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});
