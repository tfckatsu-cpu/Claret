# FAF UI quick reference

- **LuaPlus:** use `table.getn(t)`, `math.mod(a, b)` and `import(path)`. Do not assume Lua 5.3 syntax or semantics. Files loaded by FAF’s `import` export module globals, not a returned table. [Language and limits](luaplus.md)
- **Entry point:** find the target UI creation/destruction path before creating controls. Use the mod’s own manifest and IDs. [Mod skeleton](architecture.md#mod-skeleton)
- **Layout:** use logical values; scale once. Depth must follow the parent when the window moves up or down. Decorative controls must not intercept clicks. [MAUI layout and input](ui-code.md)
- **ReUI only:** distinguish the installed package version from each component’s API version. Confirm hooks and options against that build. [ReUI reference](reui.md)
- **Keys and profiles:** resolve the current owner by action ID. Never reset unrelated bindings or write merely by opening a panel. [Key mapper](engine.md#key-mapper) · [profiles](engine.md#profiles-and-preferences)
- **Orders:** distinguish a player’s placement mode from an issued order. Inspect the game’s handler before wrapping it. [Orders](engine.md#issuing-orders)
- **Evidence:** use a focused local fixture for logic and actual FAF for input, rendering or game commands. [Testing](testing.md)
