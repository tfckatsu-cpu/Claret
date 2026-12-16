# FAF UI pitfalls

## Find a failure by log text

Search the first useful error and its stack, not every repeated warning. Compare the affected file with the exact installed build. See [log triage](testing.md#triage-a-log).

### FAF and LuaPlus

| Symptom | First check |
|---|---|
| `access to nonexistent global variable` | Read the import/compile failure first, then check whether the module really exports the symbol. A returned table does not export it. For an optional member of an existing strict module table, use `rawget(module, key)`; it does not diagnose a broken import. |
| Compiler fails far from the edited line | Look for unsupported syntax, especially `#`, or a function that exceeds the upvalue limit. See [LuaPlus](luaplus.md). |
| `table index is nil` after removing a tracked unit | Check array holes, cached IDs and stale references. Don’t infer “out of bounds” without the failing key. |

## Engine traps

- A temporary runtime keymap is not a saved keymap. Inspect both after rebinding or opening the game’s key dialog. [Key mapper](engine.md#key-mapper)
- An on-screen panel can be invisible to the eye but still block the map. Check hit regions, retained controls and layout cycles. [UI implementation](ui-code.md)
- Refreshing selection from inside a selection callback can re-enter it; inspect the native callback order and confirm your deferred work still applies. [Selection](engine.md#selection)
- A build stamp says which code loaded. Local tests and a warning-free log do not prove that the changed behavior was exercised. [Testing](testing.md#in-game-checks)
