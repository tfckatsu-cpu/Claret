// A shipped manifest must declare UI-only status directly, without execution.
// This is a conservative declaration check, not a sandbox for arbitrary Lua.
function checkUiOnly(file, source, parser) {
  // Lua strings contain bytes. Decode AST string literals (including escaped
  // keys) without rejecting UTF-8 manifest descriptions as non-Latin-1 text.
  const bytes = Buffer.from(source, 'utf8').toString('latin1');
  const ast = parser.parse(bytes, {
    luaVersion: '5.1', scope: true, locations: true, ranges: true,
    encodingMode: 'pseudo-latin1',
  });
  const globals = (node, name) =>
    node?.type === 'Identifier' && node.name === name && node.isLocal === false;
  const namedField = node => node?.type === 'MemberExpression' ? node.identifier.name :
    node?.type === 'IndexExpression' && node.index.type === 'StringLiteral' ? node.index.value : null;
  // Recognize explicit built-in environment access and self references,
  // not arbitrary function return values or user-defined table aliases.
  const accessor = (node, name) => globals(node, name) ||
    (namedField(node) === name && environment(node.base));
  function environment(node) {
    return accessor(node, '_G') ||
      (node?.type === 'CallExpression' && accessor(node.base, 'getfenv'));
  }
  // An unknown environment index might name ui_only. Ordinary metadata
  // fields and unrelated literal keys are not restrictions on the manifest.
  const mayNameUiOnly = key => key?.type === 'StringLiteral' ? key.value === 'ui_only' :
    !['NumericLiteral', 'BooleanLiteral', 'NilLiteral'].includes(key?.type);
  const indirect = node =>
    (node?.type === 'MemberExpression' && environment(node.base) &&
      node.identifier.name === 'ui_only') ||
    (node?.type === 'IndexExpression' && environment(node.base) && mayNameUiOnly(node.index));
  const top = new Set(ast.body);
  let declaration = null;
  const returns = [];
  function fail(node, reason) {
    throw new Error(`${file}:${node?.loc.start.line || 1}: ui_only must be a single unconditional global literal true assignment; ${reason}`);
  }
  function visit(node, parent, inFunction) {
    if (!node || typeof node !== 'object' || !node.type) return;
    if (node.type === 'AssignmentStatement') {
      node.variables.forEach((variable, i) => {
        if (indirect(variable)) fail(variable, 'indirect environment write');
        if (!globals(variable, 'ui_only')) return;
        const value = node.init[i];
        if (!top.has(node) || declaration || value?.type !== 'BooleanLiteral' || value.value !== true) {
          fail(variable, 'conditional, duplicate, or non-true assignment');
        }
        declaration = node;
      });
    } else if (node.type === 'FunctionDeclaration' &&
        (globals(node.identifier, 'ui_only') || indirect(node.identifier))) {
      fail(node, 'function overwrites the declaration');
    } else if (node.type === 'ReturnStatement' && !inFunction) {
      returns.push(node);
    } else if (node.type === 'CallExpression') {
      if (accessor(node.base, 'rawset') && environment(node.arguments[0]) &&
          mayNameUiOnly(node.arguments[1])) fail(node, 'indirect environment write');
    }
    // Prevent simple environment aliases/escapes from hiding a write behind
    // a different table name. Explicit unrelated field access is still valid.
    if (environment(node)) {
      const fieldBase = (parent?.type === 'MemberExpression' || parent?.type === 'IndexExpression') &&
        parent.base === node;
      const rawsetTarget = parent?.type === 'CallExpression' && accessor(parent.base, 'rawset') &&
        parent.arguments[0] === node;
      if (!fieldBase && !rawsetTarget) fail(node, 'manifest environment escapes direct inspection');
    }
    if (accessor(node, 'setfenv')) fail(node, 'manifest environment replacement');
    if (accessor(node, 'getfenv') && !(parent?.type === 'CallExpression' && parent.base === node)) {
      fail(node, 'environment accessor escapes direct inspection');
    }
    for (const value of Object.values(node)) {
      if (Array.isArray(value)) {
        for (const child of value) visit(child, node, inFunction || node.type === 'FunctionDeclaration');
      } else {
        visit(value, node, inFunction || node.type === 'FunctionDeclaration');
      }
    }
  }
  // Traverse statements, not parser metadata (including ast.globals).
  for (const statement of ast.body) visit(statement, ast, false);
  if (!declaration) fail(ast, 'declaration is missing');
  if (returns.some(node => node.range[0] < declaration.range[0])) {
    fail(declaration, 'an earlier return can bypass the declaration');
  }
}
module.exports = { checkUiOnly };
