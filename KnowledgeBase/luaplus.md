# LuaPlus dialect and module loading

> **Answers:** why a module fails at load, why `Create` is missing and which syntax a tool may reject. **Next:** [log triage](testing.md#triage-a-log).

FAF uses [LuaPlus 5.01](https://faforever.github.io/fa/development/start-here/lua-syntax), not stock Lua 5.1. Check both the target game and your project's tooling; their accepted languages differ.

## Syntax to avoid in FAF UI mods

Distinguish a game incompatibility from a project rule or parser limitation. These spellings avoid common mismatches:

| Construct | Difference | Safer spelling |
|---|---|---|
| `#t` | `#` starts a comment in FAF. The rest of the line disappears; this can break loading. | `table.getn(t)` for a dense list; see [length tracking](#recorded-table-lengths) |
| `continue` | FAF supports the statement; stock Lua parsers may not. It is not a safe identifier. | restructure with `if`/`elseif` |
| `goto` and labels, `//` floor division | Not Lua 5.0 syntax | helper or flag; `math.floor(a / b)` |
| `f(x, ...)`, `return ...`, `{...}` | Expression-style varargs can break loading; don't infer support from a newer compiler. | pass fixed arguments or an explicit table |
| `!=` | FAF alternative, not standard Lua | `~=`; use `and` and `or` for logic |
| `a ^ b` | FAF bitwise XOR, not exponentiation | `math.pow(a, b)` for powers |
| `a % b` | Modulo operator unavailable | `math.mod(a, b)` after checking the divisor |

## Runtime traps

These are conservative patterns for FAF 3841. Exercise them through the actual callback, including a second invocation. A newer interpreter can accept code the game rejects.

| Symptom | Safer implementation and check |
|---|---|
| An unbounded maximum crashes arithmetic | Don't assume `math.huge`; the [3841 stock comment](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Projectile.lua#L975-L984) describes it as unavailable. Keep `nil` for “no limit” and test `limit == nil or value <= limit`. In a modern test VM, also exercise numeric startup and clock validation with `math.huge` absent; check zero, missing and nonfinite readings. A finite reading must not depend on an unavailable constant. |
| `table.concat` fails on mixed rows | Render each present field into a string first. Supply a deliberate placeholder for missing values; append to a dense array. |
| A replacement table fails in `string.gsub` | Use a function: `string.gsub(text, '$(%w+)', function(k) return names[k] or ('$' .. k) end)`. Test an unknown key. |
| Missing bytes or damaged text | Read one byte at a time with `string.byte(s, i)`. Byte offsets are not character positions. For edit controls use the [Unicode and focus example](ui-code.md#input-and-focus). |
| Arguments disappear after `nil` | Use `apply(first, optional, last)` instead of `unpack` on a sparse array. Check that the last value still arrives. |
| Every button selects the last row | Bind a new local inside each iteration, e.g. `local id = row.id` then `button.OnClick = function() choose(id) end`. Click the first and last after the loop. |
| Probing an optional name throws | Check `rawget` on the loaded module itself; see [lazy imports](#module-system). |

Reference: [Lua 5.0 string library](https://www.lua.org/manual/5.0/manual.html#5.3) and [FAF dialect notes](https://faforever.github.io/fa/development/start-here/lua-syntax). Verify individual extensions on the target build.

## Recorded table lengths

`table.insert` and `table.remove` update a recorded size. Direct writes don't. Two failure cases:

- Insert two items, then clear slot 2 with `nil`: `table.getn` can still report 2.
- Remove the last item with `table.remove`, then write slot 1 directly: the recorded length can stay **zero**.

Use library operations for both growth and shrinkage, or maintain your own count for swap-removal and appends. Exercise empty → refill in the target runtime. Modern Lua can mask this bug.

Evidence: Lua 5.0.3 [table updates](https://www.lua.org/source/5.0/ltablib.c.html) and [length lookup](https://www.lua.org/source/5.0/lauxlib.c.html#luaL_getn), checked 2026-12-16. A FAF 3841 log confirmed a failure after pruning a tracked-unit array, not every possible sequence above.

## Module system

On a cache miss, `import(path)` registers the module environment **before** running the file, then loads it immediately. It returns that table, **not** the chunk's return value. A cycle can see a partially initialized environment.

```lua
-- /mods/ExampleOverlay/modules/Panel.lua
function Create(deps)
    return { refresh = deps.refresh }
end
```

```lua
-- In the calling module:
local panel = import('/mods/ExampleOverlay/modules/Panel.lua')
local function CreateView(refreshPanel)
    return panel.Create({ refresh = refreshPanel })
end
```

| Symptom | Check first |
|---|---|
| `Error importing` | Find the earlier warning. A failed `doscript` removes the cache entry and raises an import error. Fix that load failure first. If another loaded module captured the partial environment during a cycle, a successful retry creates a new environment but does not update that old reference. Recheck dependent modules in a clean session; do not assume retrying one import reloads its callers. |
| `access to nonexistent global variable "Create"` | Check the file, cycles and exports. A file-level `return { Create = ... }` does not export a module field. After `local function Create()`, `Create = Create` still writes the local. |
| An optional export seems absent | Normal field lookup falls back to `_G` and may raise or find an unrelated global. On a **loaded** module use `rawget(module, key)` to inspect only its own field. |

`lazyimport(path)` or `import(path, true)` on a miss defers execution until a missing field is read or written through the metatable. `rawget` bypasses loading. The cache uses lowercase paths; a later ordinary import can return an existing lazy table without forcing it.

- **Relative imports:** the [3841 loader](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/system/import.lua#L135-L155) gives each imported module its own `import` and `lazyimport`. It resolves a path not starting with `/` against that module's directory via [`FileCollapsePath`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/Core.lua#L205-L209), then calls the global loader. For example, `import('./Panel.lua')` inside `modules/Host.lua` targets a sibling, not the process working directory. An absolute virtual path bypasses this relative resolution. A test adapter must preserve the owning module directory and shared lowercase loader/cache keys, not treat every relative name as a global path. Lowercasing in the loader does not guarantee filesystem case behavior.

Source: [3840 loader](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/system/import.lua#L21-L178) and [3841 loader](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/system/import.lua#L21-L178), checked 2026-12-16.

## Limits

- Budget [32 upvalues per function](https://www.lua.org/source/5.0/llimits.h.html). Newer tools may count `_ENV`; LuaPlus has no such upvalue.
- `io` and `os` are unavailable to normal in-game UI code. Use `DiskGetFileInfo(path)` for an existence check in the game's virtual filesystem.
- Handle expected failures at boundaries. Measure before adding repeated `pcall` calls in a frame or key loop.
- Use `GetSystemTimeSeconds()` in UI; don't assume `GetSystemTimeSecondsOnlyForProfileUse()` is available.

## Types

MAUI classes such as `Bitmap` and `Group` can be callable tables with `__call`. A function-only type guard rejects them; a table check alone does not establish callability. Verify the constructor contract.

## Errors

- Prefix `LOG` and `WARN` messages with the owning mod and build. Distinguish a failed dependency from a downstream missing field.
- Fail before mutating state when possible. A thrown callback can interrupt cleanup; handle expected rejection in the owning interface.

## What a normal Lua compiler can check

A parser can catch syntax errors in its own dialect. It cannot prove module loading, rendering, input or order execution. Identify the target by `lua/version.lua` rather than archive name; reproduce the failing path there.
