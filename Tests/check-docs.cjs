'use strict';

// Offline checks for the maintainer route, standalone guide and local handoff.
const fs = require('node:fs');
const path = require('node:path');
const checkLinks = require('./check-doc-links.cjs');
const checkDocApi = require('./check-doc-api.cjs');
process.chdir(path.resolve(__dirname, '..'));

const args = process.argv.slice(2);
if (args.length && (args.length !== 2 || args[0] !== '--target' || !['live', 'repo'].includes(args[1]))) {
  console.error('Usage: node Tests/check-docs.cjs [--target repo|live]');
  process.exit(1);
}
const live = args[1] === 'live';
const root = live ? '../mods' : 'mods';
const statusPath = 'Stage/stage-1-status.md';
const commands = '.opencode/commands';
let errors = 0;
function report(file, line, message) {
  console.error(`${file}:${line}: ${message}`);
  errors++;
}
function read(file) {
  if (!fs.existsSync(file)) {
    report(file, 1, 'Missing file');
    return '';
  }
  return fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
}
function entries(dir) {
  if (!fs.existsSync(dir)) {
    report(dir, 1, 'Missing directory');
    return [];
  }
  return fs.readdirSync(dir, { withFileTypes: true });
}

const files = ['AGENTS.md', 'README.md', 'DEVELOPING.md'];
const routes = new Map();
const actionIndex = 'KnowledgeBase/native-key-actions.md';
const coreGuide = 'Context/reference/architecture.md';
for (const dir of ['KnowledgeBase', 'Context', 'Context/archive', 'Context/reference']) {
  const index = `${dir}/README.md`;
  const targets = new Set();
  for (const entry of entries(dir)) {
    if (!entry.isFile() || !entry.name.endsWith('.md')) continue;
    const file = `${dir}/${entry.name}`;
    if (file !== index) targets.add(file);
    if (file !== actionIndex) files.push(file);
  }
  if (dir === 'KnowledgeBase') targets.add(actionIndex);
  if (dir === 'Context') targets.add('Context/reference/README.md');
  if (dir === 'Context/reference') targets.add(coreGuide);
  routes.set(index, targets);
}

if (!files.includes(coreGuide)) report(coreGuide, 1, 'Required Core API reference is missing');

// OpenCode discovers .opencode/skills and additional configured project roots.
const config = '.opencode/opencode.json';
const skillRoots = JSON.parse(read(config) || '{}').skills ?? [];
if (!skillRoots.includes('./Skills')) report(config, 1, 'Skills root is not configured');
const skills = new Set();
for (const dir of ['Skills', '.opencode/skills']) {
  for (const entry of entries(dir)) {
    if (!entry.isDirectory() || !entry.name.startsWith('claret-')) continue;
    if (skills.has(entry.name)) report(dir, 1, `Duplicate skill ID: ${entry.name}`);
    skills.add(entry.name);
    files.push(`${dir}/${entry.name}/SKILL.md`);
  }
}
for (const name of ['resume', 'handoff', 'checkpoint']) files.push(`${commands}/${name}.md`);

// Check only a few unambiguous signals; reviewers still catch unlabeled policy.
function checkPublicScope(file, lineNumber, line) {
  if (/claret|in_claret/i.test(line) ||
      /(?:^|[^\w./-])(?:\.{1,2}[\\/])*(?:Stage|\.tools|\.local|\.opencode|Context|Tests|Skills)[\\/]/.test(line)) {
    report(file, lineNumber, 'Project-specific reference in standalone guide');
  }
}
// The snapshot is a lookup table, not prose. Check its declared size without a network fetch.
const catalog = read(actionIndex);
const actionIds = new Set();
for (const [i, line] of catalog.split('\n').entries()) {
  checkPublicScope(actionIndex, i + 1, line);
  const id = line.match(/^- `([^`\s]+)` \| /)?.[1];
  if (!id) continue;
  if (actionIds.has(id)) report(actionIndex, i + 1, `Duplicate action ID: ${id}`);
  actionIds.add(id);
}
const declaredCount = Number(catalog.match(/\b(\d+) unique IDs\b/)?.[1]);
if (!declaredCount || declaredCount !== actionIds.size) {
  report(actionIndex, 1, `Expected an "N unique IDs" count matching the ${actionIds.size} catalog rows`);
}

for (const file of files) {
  const text = read(file);
  if (file.endsWith('/SKILL.md') || file.startsWith(`${commands}/`)) {
    const header = text.match(/^---\n([\s\S]*?)\n---\n/)?.[1] ?? '';
    if (!/^description:[ \t]*\S.+$/m.test(header)) report(file, 1, 'Missing frontmatter description');
  }
  for (const [i, line] of text.split('\n').entries()) {
    if (/[\x00-\x08\x0b-\x1f]/.test(line)) report(file, i + 1, 'Control character in prose');
    if (file.startsWith('KnowledgeBase/')) checkPublicScope(file, i + 1, line);
    if (/UserKeyDebugKeyMap|Prefs\.SetPreference\(|GetKeyMappingDetails\([^)]+\)/.test(line)) {
      report(file, i + 1, 'Check profile and keymapper API against Context/tech-findings.md');
    }
    if (file === 'AGENTS.md' || file.startsWith('Context/README') || file.endsWith('/SKILL.md')) {
      for (const [, id] of line.matchAll(/`(claret-[a-z-]+)`/g)) {
        if (!skills.has(id)) report(file, i + 1, `Undiscovered project skill: ${id}`);
      }
    }
  }
}
// Parse only tagged examples, never execute guide code or imported game modules.
// The dependency check below also diagnoses a missing local install.
const luaParser = fs.existsSync('Tests/node_modules/luaparse/package.json')
  ? require('./node_modules/luaparse') : null;
const api = luaParser && checkDocApi(root, luaParser, read, report);
let luaExamples = 0;
const links = checkLinks(files, report, (file, fenceLine, code) => {
  if (!luaParser) return;
  luaExamples++;
  try {
    luaParser.parse(code, {
      luaVersion: '5.1', locations: true,
      onCreateNode: node => api?.checkCall(file, fenceLine, node),
    });
  } catch (error) {
    report(file, fenceLine + (error.line || 1), `Invalid Lua example: ${error.message}`);
  }
}, api?.checkRows, routes);

// Check local fixtures, including dependencies of tests skipped on the release tree.
for (const entry of entries('Tests')) {
  if (!entry.isFile() || !entry.name.endsWith('.lua')) continue;
  const file = `Tests/${entry.name}`;
  for (const [i, line] of read(file).split('\n').entries()) {
    if (/^\s*--/.test(line)) continue;
    for (const [, dep] of line.matchAll(/\b(?:loadfile|dofile)\s*\(\s*['"](Tests\/[^'"]+\.lua)['"]\s*[,)]/g)) {
      if (!fs.existsSync(dep)) report(file, i + 1, `Missing test dependency: ${dep}`);
    }
  }
}
const packages = JSON.parse(read('Tests/package.json') || '{}').dependencies ?? {};
const locked = JSON.parse(read('Tests/package-lock.json') || '{}').packages ?? {};
for (const [pkg, version] of Object.entries(packages)) {
  const installed = `Tests/node_modules/${pkg}/package.json`;
  if (locked[`node_modules/${pkg}`]?.version !== version) {
    report('Tests/package-lock.json', 1, `Lock does not match pinned ${pkg} ${version}`);
  }
  if (!fs.existsSync(installed) || JSON.parse(read(installed)).version !== version) {
    report('Tests/package.json', 1, `Expected ${pkg} ${version}; run npm ci --prefix Tests --ignore-scripts`);
  }
}

// Read the handoff contract from the command itself, not a second list of fields.
const schema = read(`${commands}/handoff.md`).match(/```text\n(.*?)\n([\s\S]*?)\n```/);
const labels = Array.from((schema?.[2] ?? '').matchAll(/^- (.+?): /gm), m => m[1]);
if (schema?.[1] !== '## Передача сессии (handoff)' || labels.length !== 6 ||
    new Set(labels).size !== 6 || labels.at(-1) !== 'Следующее действие') {
  report(`${commands}/handoff.md`, 1, 'Expected one six-field handoff ending in Следующее действие');
}
const status = live && fs.existsSync(statusPath) ? read(statusPath) : null;
if (status !== null) {
  if (status.length >= 5000) report(statusPath, 1, `Status too long: ${status.length}`);
  const sections = status.split(/^## /m).slice(1).map(s => s.trimEnd().split('\n'));
  const required = ['Последние изменения', 'Проверки, ожидающие FAF', 'Открытые вопросы'];
  for (const name of required) {
    if (sections.filter(([title]) => title === name).length !== 1) report(statusPath, 1, `Expected one section: ${name}`);
  }
  const extra = sections.filter(([name]) => !required.includes(name));
  if (extra.length > 1 || (extra.length && `## ${extra[0][0]}` !== schema?.[1])) {
    report(statusPath, 1, 'Unexpected section or duplicate handoff');
  } else if (extra.length) {
    const rows = extra[0].slice(1).filter(s => s.trim());
    if (rows.length !== labels.length) report(statusPath, 1, 'Incomplete or extra handoff rows');
    labels.forEach((label, i) => {
      const prefix = `- ${label}: `;
      const value = rows[i]?.startsWith(prefix) ? rows[i].slice(prefix.length).trim() : '';
      if (!value || /^<.*>$/.test(value) || ((i === 0 || i === labels.length - 1) && /^(нет|—|-|TODO)$/i.test(value))) {
        report(statusPath, 1, `Missing or invalid handoff field: ${label}`);
      }
    });
  }
}

// Compare only the chosen tree. Dated examples need not match current releases.
const versions = status?.split('\n').filter(line => line.startsWith('Рабочие версии:'));
const mods = ['Core', 'Hotbuild', 'UI', 'QoL', 'Cinema'];
if (live || fs.existsSync(`${root}/ClaretHardcore`)) mods.push('Hardcore');
const records = versions?.[0]?.slice('Рабочие версии:'.length).trim().replace(/\.$/, '').split(/;\s*/) ?? [];
if (versions && (versions.length !== 1 || records.length !== mods.length)) {
  report(statusPath, 1, 'Expected one Рабочие версии line with one entry per working mod');
}
const uids = new Map();
const edgePage = 'Context/dependency-map.md';
// This table describes release mirrors, not unpublished working versions.
const edges = live ? [] : read(edgePage).split('\n').map((line, i) => ({
  line: i + 1, cells: line.split('|').map(cell => cell.trim()),
}));
const requirements = [];
const providers = new Map();
const minimums = [];
for (const name of mods) {
  const mod = `Claret${name}`;
  const dir = `${root}/${mod}`;
  const file = `${dir}/mod_info.lua`;
  const manifest = read(file);
  const uid = manifest.match(/^uid\s*=\s*['"]([^'"]+)['"]/m)?.[1];
  const reui = manifest.match(/^ReUI\s*=\s*['"]([^'"]+)['"]/m)?.[1];
  const main = read(`${dir}/Main.lua`);
  const version = main.match(/^Version\s*=\s*['"](\d+\.\d+\.\d+)['"]/m)?.[1];
  const heading = read(`${dir}/README.md`).match(/^# .*?(\d+\.\d+\.\d+)/m)?.[1];
  if (!uid || uids.has(uid)) report(file, 1, `Missing or duplicate UID: ${uid}`);
  uids.set(uid, mod);
  if (!version || heading !== version || reui !== `${mod}=${version}`) {
    report(file, 1, `Inconsistent build: Main ${version}, ReUI ${reui}, README ${heading}`);
  }
  const requires = manifest.match(/^requires\s*=\s*\{([^}]*)\}/m)?.[1] ?? '';
  for (const [, dep] of requires.matchAll(/['"]([^'"]+)['"]/g)) requirements.push([file, dep]);
  providers.set(mod, version);
  if (luaParser) {
    try {
      const { body } = luaParser.parse(main, { luaVersion: '5.1', locations: true });
      const fields = body.flatMap(({ expression: call }) => {
        const callee = call?.base;
        if (callee?.base?.name !== 'ReUI' || callee.indexer !== '.' || callee.identifier.name !== 'Require') return [];
        const table = call.type === 'TableCallExpression' ? call.arguments : call.arguments[0];
        return table?.fields ?? [];
      });
      let needsCore = false;
      for (const field of fields) {
        if (field.type !== 'TableValue') continue;
        const match = field.value.raw?.match(/^['"]\s*(Claret\w+)\s*>=\s*(\d+\.\d+\.\d+)\s*['"]$/);
        if (!match) continue;
        if (match[1] === 'ClaretCore') needsCore = true;
        minimums.push([`${dir}/Main.lua`, field.loc.start.line, match[1], match[2]]);
      }
      if (name !== 'Core' && !needsCore) report(`${dir}/Main.lua`, 1, 'Expected ClaretCore >= x.y.z in ReUI.Require');
    } catch (error) {
      report(`${dir}/Main.lua`, error.line || 1, error.message);
    }
  }
  if (versions && !records.includes(`${name} ${version} (\`${uid}\`)`)) {
    report(statusPath, 1, `Expected ${name} ${version} (${uid}) in Рабочие версии`);
  }
}
for (const [file, uid] of requirements) {
  if (uid.startsWith('claret-') && !uids.has(uid)) report(file, 1, `Unknown Claret dependency: ${uid}`);
}
for (const [file, line, mod, minimum] of minimums) {
  if (!live && mod === 'ClaretCore') {
    const owner = path.basename(path.dirname(file));
    const rows = edges.filter(({ cells }) => cells[1] === owner);
    const pins = requirements.some(([manifest, uid]) =>
      path.dirname(manifest) === path.dirname(file) && uids.get(uid) === mod);
    const pin = pins ? 'Yes' : 'No';
    if (rows.length !== 1 || rows[0].cells[3] !== minimum || rows[0].cells[4] !== pin) {
      report(edgePage, rows[0]?.line ?? 1, `Expected one ${owner} row with Core minimum ${minimum} and UID pin ${pin}`);
    }
  }
  const version = providers.get(mod);
  if (!version || version.localeCompare(minimum, 'en', { numeric: true }) < 0) {
    report(file, line, `Requires ${mod} >= ${minimum}; selected tree has ${version ?? 'no provider'}`);
  }
}

console.log(`Docs (${live ? 'live' : 'repo'}): ${files.length} files, ${links} links, ${luaExamples} Lua examples, ${api?.size ?? 0} Core signatures, ${skills.size} skills, ${mods.length} mods, ` +
  `status ${status === null ? 'not checked' : `${status.length} chars`}, ${errors} errors`);
if (errors) process.exitCode = 1;
