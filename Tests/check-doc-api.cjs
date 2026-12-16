'use strict';

// Inspect the literal Core exports without loading FAF or running guide snippets.
const guide = 'Context/reference/architecture.md';
const named = (body, name) => body?.find(node =>
  node.type === 'FunctionDeclaration' && node.identifier?.name === name);
const localValue = (body, name) => body?.find(node =>
  node.type === 'LocalStatement' && node.variables[0]?.name === name)?.init[0];
const returned = body => body?.find(node => node.type === 'ReturnStatement')?.arguments[0];
const field = (table, name) => table?.fields?.find(node => node.key?.name === name)?.value;

function member(node) {
  if (node?.type === 'Identifier') return node.name;
  if (node?.type === 'MemberExpression') return member(node.base) + node.indexer + node.identifier.name;
  return '';
}

module.exports = function checkDocApi(root, parser, read, report) {
  const dir = `${root}/ClaretCore`;
  const mainFile = `${dir}/Main.lua`;
  const signatures = new Map();
  function parse(file) {
    try {
      return parser.parse(read(file), { luaVersion: '5.1', locations: true }).body;
    } catch (error) {
      report(file, error.line || 1, `Cannot inspect Core API: ${error.message}`);
      return [];
    }
  }
  function add(name, fn, file, line) {
    if (fn?.type !== 'FunctionDeclaration') {
      report(file, line, `Cannot resolve exported function ${name}`);
      return;
    }
    if (signatures.has(name)) report(file, line, `Duplicate export: ${name}`);
    const args = fn.parameters.map(p => p.name ?? p.raw);
    signatures.set(name, { file, line, args, text: `${name}(${args.join(', ')})` });
  }

  const main = named(parse(mainFile), 'Main')?.body;
  const core = returned(main);
  const ref = field(core, 'APIv1');
  const api = ref?.type === 'Identifier' ? localValue(main, ref.name) : ref;
  if (!core?.fields || !api?.fields || field(api, 'Version')?.value !== 1) {
    report(mainFile, ref?.loc.start.line ?? 1, 'Expected Main to return Core with APIv1.Version = 1');
    return null;
  }

  // Follow the two localization providers used by Main, including the table
  // returned by PublicLocalization.Create. Their private methods are not exports.
  const providers = new Map();
  for (const [moduleName, property] of [['Localization', 'Localization'], ['PublicLocalization', 'Create']]) {
    const path = `/mods/ClaretCore/modules/${moduleName}.lua`;
    const file = `${dir}/modules/${moduleName}.lua`;
    const body = parse(file);
    const factory = property === 'Create';
    const methods = factory ? named(body, property)?.body : body;
    const owner = factory ? returned(methods)?.name : property;
    for (const node of main) {
      if (node.type !== 'LocalStatement') continue;
      const init = node.init[0];
      const prop = factory ? init?.base : init;
      const source = prop?.base;
      if (prop?.identifier?.name !== property || prop.indexer !== '.' || source?.base?.name !== 'import' ||
          source.arguments?.[0]?.raw?.slice(1, -1) !== path) continue;
      providers.set(node.variables[0].name, { methods, owner, file });
    }
  }

  function collect(table, prefix) {
    for (const node of table.fields) {
      const { key, value } = node;
      const name = `${prefix}.${key?.name}`;
      const line = node.loc.start.line;
      if (name === 'api.Version') continue;
      if (name === 'api.Localization' && value.fields) {
        collect(value, name);
        continue;
      }
      if (value.type === 'MemberExpression') {
        const provider = providers.get(value.base.name);
        const fn = provider?.methods?.find(n => n.type === 'FunctionDeclaration' &&
          member(n.identifier) === `${provider.owner}.${value.identifier.name}`);
        if (fn) add(name, fn, provider.file, fn.loc.start.line);
        else report(mainFile, line, `Cannot resolve ${name} from ${member(value)}`);
        continue;
      }
      const fn = value.type === 'Identifier' ? named(main, value.name) : value;
      // The root also contains data, tables and conditional integration hooks.
      if (prefix === 'core' && fn?.type !== 'FunctionDeclaration') continue;
      add(name, fn, mainFile, line);
    }
  }
  collect(core, 'core');
  collect(api, 'api');

  const lifecycle = `${dir}/modules/Lifecycle.lua`;
  const scope = named(named(parse(lifecycle), 'Create')?.body, 'NewScope')?.body;
  const owner = returned(scope)?.name;
  if (!owner) report(lifecycle, 1, 'Cannot find the scope returned by NewScope');
  for (const fn of scope ?? []) {
    const id = fn.identifier;
    if (owner && fn.type === 'FunctionDeclaration' && id?.base?.name === owner) {
      add(`scope${id.indexer}${id.identifier.name}`, fn, lifecycle, fn.loc.start.line);
    }
  }

  return {
    size: signatures.size,
    checkRows(file, rows) {
      if (file !== guide) return;
      const documented = new Set();
      for (const { line, code } of rows) {
        if (!/^(?:api|core|scope)[.:]/.test(code)) continue;
        const name = code.split('(')[0];
        const actual = signatures.get(name);
        if (documented.has(name)) report(guide, line, `Duplicate API row: ${name}`);
        documented.add(name);
        if (!actual) report(guide, line, `Unknown Core call: ${name}`);
        else if (code.replace(/\s/g, '') !== actual.text.replace(/\s/g, '')) {
          report(guide, line, `Expected ${actual.text} from ${actual.file}:${actual.line}`);
        }
      }
      for (const [name, info] of signatures) {
        if (!documented.has(name)) report(info.file, info.line, `Missing ${info.text} in ${guide}`);
      }
    },
    checkCall(file, fenceLine, node) {
      if (file !== guide || !node.type.endsWith('CallExpression')) return;
      const name = member(node.base);
      if (!/^(?:api|core|scope)[.:]/.test(name)) return;
      const actual = signatures.get(name);
      const count = node.type === 'CallExpression' ? node.arguments.length : 1;
      if (!actual) report(file, fenceLine + node.loc.start.line, `Unknown Core call: ${name}`);
      else if (count !== actual.args.length) {
        report(file, fenceLine + node.loc.start.line, `Expected ${actual.text}, got ${count} arguments`);
      }
    },
  };
};
