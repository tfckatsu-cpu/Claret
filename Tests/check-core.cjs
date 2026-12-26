const fs = require('node:fs');
const path = require('node:path');
const { performance } = require('node:perf_hooks');
const started = performance.now();
process.chdir(path.resolve(__dirname, '..'));

function usageError(message) {
  console.error(message);
  process.exit(1);
}

const args = process.argv.slice(2);
const seen = new Set();
let quiet = false;
let timings = false;
const patterns = new Set();
let target = 'live';
for (let index = 0; index < args.length; index++) {
  const flag = args[index];
  if (!['--quiet', '--timings', '--only', '--target'].includes(flag)) usageError(`Unknown option: ${flag}`);
  if (flag !== '--only' && seen.has(flag)) usageError(`Repeated option: ${flag}`);
  seen.add(flag);
  if (flag === '--quiet') { quiet = true; continue; }
  if (flag === '--timings') { timings = true; continue; }
  const value = args[++index];
  if (flag === '--only') {
    if (!value || value.startsWith('--')) usageError('Expected a pattern after --only');
    patterns.add(value);
  } else {
    if (value !== 'live' && value !== 'repo') usageError('Expected live or repo after --target');
    target = value;
  }
}
const modsRoot = target === 'repo' ? 'mods' : '../mods';
const hardcore = `${modsRoot}/ClaretHardcore`;
const includeHardcore = target === 'live' || fs.existsSync(hardcore);
const skipped = [];
// Every top-level test file is auto-discovered; only *-helper.lua is reserved.
const available = fs.readdirSync(__dirname, { withFileTypes: true })
  .filter((entry) => entry.isFile() && entry.name.endsWith('.lua') && !entry.name.endsWith('-helper.lua'))
  .map((entry) => entry.name);
// Validate every selector so one good match cannot hide a typo in another.
const selected = new Set();
for (const pattern of patterns) {
  const matches = available.filter((name) => name.includes(pattern));
  if (!matches.length) usageError(`No Lua test files match --only ${JSON.stringify(pattern)}`);
  for (const name of matches) selected.add(name);
}
const testFiles = available
  .filter((name) => !patterns.size || selected.has(name))
  .filter((name) => {
    if (includeHardcore || name !== 'claret-hardcore.lua') return true;
    skipped.push(name);
    return false;
  })
  .sort();
for (const name of skipped) console.log(`SKIP: ${name} (no ClaretHardcore release mirror)`);
if (!testFiles.length && skipped.length) {
  usageError(`Test files: 0 passed, 0 failed, ${skipped.length} skipped; no runnable tests for ${target}`);
}
if (testFiles.length === 0) usageError('No Lua test files discovered');

const modDirs = Object.fromEntries(
  ['ClaretCore', 'ClaretHotbuild', 'ClaretUI', 'ClaretCinema', 'ClaretQoL'].map((name) => [name, `${modsRoot}/${name}`]),
);
if (includeHardcore) modDirs.ClaretHardcore = hardcore;
const { ClaretCore: core, ClaretHotbuild: hotbuild, ClaretUI: ui, ClaretCinema: cinema, ClaretQoL: qol } = modDirs;
console.log(target === 'repo' ? 'Target: repository mirrors in mods/' : 'Target: working mods in ../mods/');
for (const dir of Object.values(modDirs)) {
  if (!fs.existsSync(`${dir}/mod_info.lua`)) {
    const hint = target === 'live' ? ' For a checkout without installed mods, use --target repo.' : '';
    usageError(`Missing ${target} mod manifest: ${dir}/mod_info.lua.${hint}`);
  }
}

let parser, lua, lauxlib, lualib, to_luastring, to_jsstring;
try {
  parser = require('./node_modules/luaparse');
  ({ lua, lauxlib, lualib, to_luastring, to_jsstring } = require('./node_modules/fengari'));
} catch (error) {
  if (error.code !== 'MODULE_NOT_FOUND') throw error;
  usageError('Test dependencies are missing. Run npm ci --prefix Tests --ignore-scripts');
}
// Check all selected-tree shipped manifests, even in a focused --only run.
const { checkUiOnly } = require('./manifest-ui-only.cjs');
for (const dir of Object.values(modDirs)) {
  const file = path.join(dir, 'mod_info.lua');
  checkUiOnly(file, fs.readFileSync(file, 'utf8'), parser);
}
// Checking live closures misses temporary functions such as pcall(function() ... end).
// Inspect the pinned Fengari compiler's nested prototypes without running the module.
function checkUpvalues(file, source) {
  const L = lauxlib.luaL_newstate();
  try {
    const bytes = to_luastring(source);
    if (lauxlib.luaL_loadbuffer(L, bytes, bytes.length, to_luastring(`@${file}`)) !== lua.LUA_OK) {
      throw new Error(lua.lua_tojsstring(L, -1));
    }
    const pending = [lua.lua_topointer(L, -1).p];
    while (pending.length) {
      const fn = pending.pop();
      // LuaPlus resolves globals without Fengari's implicit _ENV upvalue.
      const captures = fn.upvalues.filter(u => to_jsstring(u.name.getstr()) !== '_ENV');
      if (captures.length > 32) {
        throw new Error(`${file}:${fn.linedefined}: ${captures.length} upvalues (FAF LuaPlus limit: 32)`);
      }
      pending.push(...fn.p);
    }
  } finally {
    lua.lua_close(L);
  }
}
let count = 0;
function check(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) check(file);
    else if (file.endsWith('.lua')) {
      const source = fs.readFileSync(file, 'utf8');
      const ast = parser.parse(source, { luaVersion: '5.1' });
      checkUpvalues(file, source);
      // FAF's LuaPlus reserves `continue` even though stock Lua 5.1 does not.
      // Inspect identifiers in the syntax tree so strings/comments do not trigger it.
      const pending = [ast];
      while (pending.length) {
        const node = pending.pop();
        if (!node || typeof node !== 'object') continue;
        if (node.type === 'Identifier' && node.name === 'continue') {
          throw new Error(`${file}: FAF-reserved identifier "continue"`);
        }
        // LuaPlus has no length operator; production code must use table.getn.
        if (node.type === 'UnaryExpression' && node.operator === '#') {
          throw new Error(`${file}: FAF LuaPlus does not support the # length operator`);
        }
        if (node.type === 'BinaryExpression' && node.operator === '^') {
          throw new Error(`${file}: ^ is XOR in FAF but exponentiation in local tests; use math.pow for powers`);
        }
        if (node.type === 'BinaryExpression' && node.operator === '%') {
          throw new Error(`${file}: FAF LuaPlus does not support the % modulo operator; use math.mod`);
        }
        for (const value of Object.values(node)) {
          if (Array.isArray(value)) pending.push(...value);
          else if (value && typeof value === 'object') pending.push(value);
        }
      }
      count++;
    }
  }
}
for (const dir of Object.values(modDirs)) check(dir);
// LuaPlus rejects varargs in expression position (`f(...)`); such a module loads
// as an empty table and the game reports a missing global. Claret UI forbids
// varargs entirely, so the rule is checked on the AST, not on text.
function checkNoVarargs(dir) {
  const pending = [dir];
  while (pending.length) {
    const current = pending.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const file = path.join(current, entry.name);
      if (entry.isDirectory()) { pending.push(file); continue; }
      if (!file.endsWith('.lua')) continue;
      const ast = parser.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.1' });
      const stack = [ast];
      while (stack.length) {
        const node = stack.pop();
        if (!node || typeof node !== 'object') continue;
        if (node.type === 'VarargLiteral') throw new Error(`${file}: varargs are rejected by LuaPlus`);
        for (const value of Object.values(node)) {
          if (Array.isArray(value)) stack.push(...value);
          else if (value && typeof value === 'object') stack.push(value);
        }
      }
    }
  }
}
checkNoVarargs(ui);
checkNoVarargs(cinema);
checkNoVarargs(qol);
if (modDirs.ClaretHardcore) checkNoVarargs(hardcore);
// FAF's import returns the module environment, not the chunk's return value: a
// module that only declares `local` helpers and ends with `return { ... }`
// loads as an empty table and the caller reports a nonexistent global. Every
// module has to export its API by assigning module globals.
function checkModuleExports(dir) {
  const pending = [dir];
  while (pending.length) {
    const current = pending.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const file = path.join(current, entry.name);
      if (entry.isDirectory()) { pending.push(file); continue; }
      if (!file.endsWith('.lua')) continue;
      const body = parser.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.1' }).body;
      const last = body[body.length - 1];
      if (!last || last.type !== 'ReturnStatement') continue;
      // `local function Create` makes later `Create = ...` assignments hit the
      // local, so only names that are still globals at that point count.
      const locals = new Set();
      let exported = false;
      const isGlobalTarget = (target) => target.type === 'Identifier' && !locals.has(target.name);
      for (const node of body) {
        if (node.type === 'LocalStatement') {
          for (const target of node.variables) if (target.type === 'Identifier') locals.add(target.name);
        } else if (node.type === 'AssignmentStatement') {
          if (node.variables.some(isGlobalTarget)) exported = true;
        } else if (node.type === 'FunctionDeclaration') {
          const name = node.identifier && node.identifier.type === 'Identifier' ? node.identifier.name : null;
          if (node.isLocal) { if (name) locals.add(name); }
          else if (name && !locals.has(name)) exported = true;
        }
      }
      if (!exported) throw new Error(`${file}: a file-level return is ignored by FAF; export the API through module globals`);
    }
  }
}
for (const dir of Object.values(modDirs)) checkModuleExports(dir);
function readLocalizationKeys(file) {
  const source = fs.readFileSync(file, 'utf8');
  const keys = { en: new Set(), ru: new Set() };
  const table = source.match(/en\s*=\s*\{([\s\S]*?)\n\s*\},\s*\n\s*ru\s*=\s*\{([\s\S]*?)\n\s*\}/);
  if (!table) throw new Error(`${file}: EN/RU tables were not found`);
  for (const [index, language] of [[1, 'en'], [2, 'ru']]) {
    const matcher = /\[\s*(['"])([^'"]+)\1\s*\]\s*=/g;
    let match;
    while ((match = matcher.exec(table[index]))) keys[language].add(match[2]);
  }
  const assignment = /Strings\.(en|ru)\s*\[\s*(['"])([^'"]+)\2\s*\]\s*=/g;
  let match;
  while ((match = assignment.exec(source))) keys[match[1]].add(match[3]);
  return keys;
}
const localizationFiles = [
  `${core}/modules/LocalizationStrings.lua`,
  `${hotbuild}/modules/LocalizationStrings.lua`,
  `${ui}/modules/LocalizationStrings.lua`,
  `${cinema}/modules/Localization.lua`,
];
const localizationKeys = { en: new Set(), ru: new Set() };
for (const file of localizationFiles) {
  const keys = readLocalizationKeys(file);
  for (const language of ['en', 'ru']) for (const key of keys[language]) localizationKeys[language].add(key);
}
for (const language of ['en', 'ru']) {
  const other = language === 'en' ? 'ru' : 'en';
  for (const key of localizationKeys[language]) {
    if (!localizationKeys[other].has(key)) throw new Error(`Localization key missing from ${other}: ${key}`);
  }
}
function checkLocalizationReferences(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) checkLocalizationReferences(file);
    else if (file.endsWith('.lua') && !file.endsWith('LocalizationStrings.lua')) {
      const source = fs.readFileSync(file, 'utf8');
      const matcher = /(['"])((?:core|hotbuild|cinema)\.[A-Za-z0-9_]+(?:\.[A-Za-z0-9_]+)*)\1/g;
      let match;
      while ((match = matcher.exec(source))) {
        const key = match[2];
        if (key.endsWith('_')) continue; // Runtime suffix, such as auto_en/auto_ru.
        if (!localizationKeys.en.has(key) || !localizationKeys.ru.has(key)) {
          throw new Error(`${file}: referenced localization key is missing from EN/RU: ${key}`);
        }
      }
    }
  }
}
checkLocalizationReferences(core);
checkLocalizationReferences(hotbuild);
checkLocalizationReferences(cinema);
// Architecture boundary: Core must never import ClaretHotbuild.
function checkCoreBoundary(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) checkCoreBoundary(file);
    else if (file.endsWith('.lua') && /import\(\s*['"]\/mods\/ClaretHotbuild/.test(fs.readFileSync(file, 'utf8'))) {
      throw new Error(`${file}: ClaretCore must not import ClaretHotbuild`);
    }
  }
}
checkCoreBoundary(core);
// Version identity: Main Version == manifest ReUI == README heading.
function checkNoChangelog(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) checkNoChangelog(file);
    else if (/^changelogs?(?:[._-]|$)/i.test(entry.name)) {
      throw new Error(`${file}: keep release notes in commits and PRs, not inside mods`);
    }
  }
}
function checkVersionIdentity(modName, dir) {
  const main = fs.readFileSync(path.join(dir, 'Main.lua'), 'utf8');
  const manifest = fs.readFileSync(path.join(dir, 'mod_info.lua'), 'utf8');
  const readme = fs.readFileSync(path.join(dir, 'README.md'), 'utf8');
  const version = (main.match(/^Version = '([^']+)'/m) || [])[1];
  const manifestVersion = (manifest.match(/ReUI = ['"][^'"]+=([\d.]+)['"]/) || [])[1];
  const readmeVersion = (readme.match(/^# .*?(\d+\.\d+\.\d+)/m) || [])[1];
  const problems = [];
  if (!version) problems.push('Main.lua Version missing');
  if (version !== manifestVersion) problems.push(`${modName}: Main ${version} != mod_info ${manifestVersion}`);
  if (version !== readmeVersion) problems.push(`${modName}: README ${readmeVersion} != Main ${version}`);
  if (problems.length) throw new Error(problems.join('; '));
  checkNoChangelog(dir);
  // Keep the existing filename-only release hygiene check in live mode.
  if (target === 'live') {
    const mirror = path.join('mods', modName);
    if (fs.existsSync(mirror)) checkNoChangelog(mirror);
  }
  const stamp = main.match(/^(?:local\s+)?BuildStamp\s*=\s*['"]([^'"\r\n]+)['"]/m)?.[1];
  return `${modName} ${version}${stamp ? ` (${stamp})` : ''}`;
}
const builds = Object.entries(modDirs).map(([name, dir]) => checkVersionIdentity(name, dir));
// Claret UI is a leaf dependency: Core and Hotbuild must never import it.
for (const dir of [core, hotbuild]) {
  const pending = [dir];
  while (pending.length) {
    const current = pending.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const file = path.join(current, entry.name);
      if (entry.isDirectory()) { pending.push(file); continue; }
      if (!file.endsWith('.lua')) continue;
      if (/import\(\s*['\"]\/mods\/ClaretUI/.test(fs.readFileSync(file, 'utf8'))) {
        throw new Error(`${file}: ${dir} must not import ClaretUI`);
      }
    }
  }
}
// LuaPlus rejects expression-form varargs accepted by the Lua 5.1 parser.
// These live integration files do not need varargs at all.
for (const file of [`${hotbuild}/Main.lua`, `${core}/modules/ReUICargoIndicator.lua`]) {
  if (fs.readFileSync(file, 'utf8').includes('...')) throw new Error(`${file}: varargs require a LuaPlus-specific check`);
}
console.log(`Builds: ${builds.join(' | ')}`);
console.log(`Static checks passed (${count} Lua files parsed; not a FAF runtime check)`);
if (timings) console.log(`Setup and static checks: ${Math.round(performance.now() - started)} ms`);
let passedCount = 0;
const failures = [];
// Keep the Lua fixtures' legacy disk paths; route only the exact mod prefix
// in repo mode. Forward optional arguments without inserting a nil environment.
const luaSetup = 'math.mod = math.fmod' + (target === 'repo' ? `
  local nativeLoadfile, nativeDofile = loadfile, dofile
  local prefix = '../mods/'
  local length = string.len(prefix)
  local function repoPath(filename)
    if type(filename) == 'string' and string.sub(filename, 1, length) == prefix then
      return '${modsRoot}/' .. string.sub(filename, length + 1)
    end
    return filename
  end
  loadfile = function(filename, ...) return nativeLoadfile(repoPath(filename), ...) end
  dofile = function(filename, ...) return nativeDofile(repoPath(filename), ...) end
` : '');
for (const [index, file] of testFiles.entries()) {
  const fileStarted = performance.now();
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  // FAF supplies this Lua 5.0 API; Fengari uses the newer spelling.
  if (lauxlib.luaL_dostring(L, to_luastring(luaSetup)) !== lua.LUA_OK) {
    const error = lua.lua_tojsstring(L, -1);
    lua.lua_close(L);
    throw new Error(`Could not initialize the ${target} Lua test harness: ${error}`);
  }
  let output = '';
  const write = process.stdout.write;
  if (quiet) process.stdout.write = function (chunk) { output += chunk.toString(); return true; };
  let result;
  try { result = lauxlib.luaL_dofile(L, to_luastring(`Tests/${file}`)); }
  finally { if (quiet) process.stdout.write = write; }
  if (result !== lua.LUA_OK) {
    const error = lua.lua_tojsstring(L, -1);
    if (quiet) {
      const lines = (error + '\n' + output).split(/\r?\n/).filter(Boolean).slice(0, 14);
      console.error(`FAIL: ${file}`);
      for (const line of lines) console.error(line);
    } else console.error(`FAIL: ${file}: ${error}`);
    failures.push(file);
  } else passedCount++;
  lua.lua_close(L);
  if (timings) {
    const elapsed = Math.round(performance.now() - fileStarted);
    if (!quiet || elapsed >= 1000 || result !== lua.LUA_OK) {
      console.log(`[${index + 1}/${testFiles.length}] ${file}: ${elapsed} ms`);
    }
  }
}
if (timings) console.log(`Total: ${Math.round(performance.now() - started)} ms`);
console.log(`Test files: ${passedCount} passed, ${failures.length} failed, ${skipped.length} skipped${failures.length ? ': ' + failures.join(', ') : ''}`);
if (failures.length) process.exitCode = 1;
