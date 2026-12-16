# LuaPlus dialect and module loading

> **Answers:** what breaks a module at load, how `import` really works, what must be exported, hard limits. **Read when:** a module fails to load, `nonexistent global variable`, `#`, `continue`, upvalue errors, `pcall` cost, `return` ignored. **Next:** [testing and debugging](testing.md).

FAF runs UI Lua on **LuaPlus 5.01**, not stock Lua 5.1. A file that compiles with lua5.1/LuaJIT can still fail to load in game. The failure is usually silent at the module level and surfaces elsewhere.

## Syntax to avoid in FAF UI mods

Choose syntax that works in the target FAF build and in the tools you use. Game dialect extensions, unsupported constructs, and individual project bans are different things.

| Construct | Why | Use instead |
|---|---|---|
| `#t` | LuaPlus treats `#` as a comment marker, not a length operator; the rest of the line is ignored, which can break module loading | `table.getn(t)`, `table.insert`, `table.remove` |
| `continue` | Stock FAF uses it as a loop statement; standard Lua parsers may reject it. Do not use it as an identifier. | restructure with `if`/`elseif` |
| `goto` / labels | Not part of the Lua 5.0 baseline; do not assume Lua 5.2 syntax is available in FAF. | helper function or flag |
| `//` integer division | Not Lua 5.0 | `math.floor(a / b)` |
| Varargs in expression position: `f(x, ...)`, `return ...`, `{...}` | Aborts the module load in LuaPlus; the module table stays empty | fixed parameters, or build a table explicitly |
| `!=`, `&&`, `||` | Game-source dialect extensions; not portable to a Lua 5.1 parser | `~=`, `and`, `or` |

LuaPlus dialect documentation describes bitwise operators and `^` as XOR. Avoid those spellings when code also has to pass stock Lua tooling; do not assume `^` means exponentiation in the target dialect. Use `math.pow` for powers.

## Recorded table lengths

After `table.insert` records a list's length, assigning `nil` to its last slot can leave `table.getn` reporting the old length. A loop can then read a missing entry even if the remaining list is dense. This can stay hidden until the first removal and may not reproduce in a modern Lua test runner.

Pair `table.insert` with `table.remove`. If you remove entries by swapping in the last item, maintain your own count for both insertions and removals. Test the list shrinking to zero and growing again.

Source: [Lua 5.0.3 table library](https://www.lua.org/source/5.0/ltablib.c.html), checked 2026-12-11. A FAF 3841 log confirmed a failure after removing an element from a tracked-unit array.

## Module system

- `import('/mods/<Mod>/modules/Foo.lua')` returns the **module environment table**, cached after the first call. It does **not** return the chunk's `return` value.
- Therefore a module must export through module globals:

```lua
-- Foo.lua: export a factory through the module environment
function Create(deps)
    return { refresh = deps.refresh }
end
```

```lua
-- wrong: loads as an empty table
local function Helper() end
return { Create = Helper }
```

```lua
-- wrong: the assignment binds to the local, nothing is exported
local function Create() end
Create = Create
```

- Caller side failure signature: `access to nonexistent global variable "Create"`.
- **Strict module tables**: reading a field that was never assigned raises `access to nonexistent global variable <name>` instead of returning `nil`. Export every public symbol; guard optional fields with `rawget` on your own table or keep a sentinel field.
- Do not assume `rawget(_G, key)` sees engine globals in imported module environments. Check the target; use ordinary access at an appropriate boundary.
- Import is lazy: a module that is never imported never runs. Heavy modules are imported on demand; `Runtime`-style modules are imported at file scope where hooks need them.
- Imports are cheap after the first call — the result is memoised per path, not per module name.

## Limits

- **32 upvalues per function.** Lua 5.3 counts `_ENV` too; FAF does not have `_ENV`. Keep nested closures shallow and hoist shared values into a table.
- No `io`/`os` in UI at runtime. `os` is unavailable; file checks use `DiskGetFileInfo(path)`.
- `math.huge` may be missing in some contexts. Use `1/0` or a large literal.
- `pcall` is comparatively expensive. Use it at boundaries only: engine calls, profile access, optional module loading. Never per frame, per list item or per key in a dispatch loop.
- `GetSystemTimeSeconds()` exists in UI. `GetSystemTimeSecondsOnlyForProfileUse()` does not exist in UI context (strict-globals error).

## Types

Maui classes (`Bitmap`, `Group`, classes built with `ClassUI`) are **callable tables with `__call`**, not functions. Guards such as `type(x) ~= 'function'` reject valid controls. Test `x == nil`, or accept `table`, or just call inside `pcall`.

## Errors

- Do not `error()` inside UI callbacks: a thrown handler leaves half-applied state and a dead control. Return `false, message` and render the message in a status line.
- Prefix `LOG` and `WARN` messages with the owning mod and build to identify the first failing component.
- Fail clearly when a required dependency is missing; avoid raising errors halfway through an event handler or while game state is temporarily changed.

## Why a normal Lua compiler proves nothing

- A stock Lua parser or an emulator can catch some errors, but neither proves how FAF loads a module. Check dialect syntax and engine behavior separately, including varargs handling, callable tables, and strict module exports.
- Identify the target archive by `lua/version.lua`, not by filename. Check the matching UI source and reproduce engine-specific failures in that build.
- A real FAF session remains the only proof for rendering, input routing and order execution.
