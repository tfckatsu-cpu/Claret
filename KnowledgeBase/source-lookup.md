# Find a stock implementation before writing another one

**No shell or no game?** Open the [task index](README.md#task-routes) and follow a pinned stock example. If the topic has none, look for a definition and a caller in the [FAF 3841 tree](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515). If your build differs, follow the same paths in its matching revision. No clone is required. Leave missing evidence explicit. An agent with neither source nor web access should not invent signatures.

**Local checkout or game data?** For loose Lua, use the editor's exact-symbol search or an existing `rg -n -w -g '*.lua' SYMBOL <root>`. For a known archive, the optional [faf_source.py](faf_source.py) reads ZIP-compatible archives directly. Python 3.9+ standard library; no dependency install, indexing, fetching, extraction, or game launch. On Windows use `py -3` (or an existing `python`); on Linux/macOS use `python3`. Run from this guide's folder or give the script's full path.

Substitute the real known paths; the helper does not scan your disks. Pick a source root **above** `lua/`, or the actual ZIP-compatible archive (e.g. `lua.nx2`). Use the game/launcher data directory or the developer's checkout, not a guessed install path. Inspect the active configuration: a [FAF development init](https://faforever.github.io/fa/development/setup) can mount loose files and other archives. An archive name or modification date does not establish version or load order.

```text
python3 faf_source.py -s "/path/to/lua.nx2" read lua/version.lua --line 30 --count 15
python3 faf_source.py -s "/path/to/lua.nx2" -s "/path/to/loose-tree" find PeekCurrentFactoryForQueueDisplay
python3 faf_source.py -s "/path/to/lua.nx2" find QueueDisplay --contains --limit 4
python3 faf_source.py -s "/path/to/lua.nx2" find GetSelectedUnits --path lua/ui/game/gamemain.lua --limit 3
```

Look at the returned `S1 path:line`, then use `read PATH --line N --count 12` on that layer. `find` matches one literal identifier, or a case-insensitive identifier fragment with `--contains`; definitions and calls are ranked using text patterns, not parsed signatures. Comments, strings and inactive hooks can match. Paths in archives may include backslashes. Exact paths compare case-insensitively. Inspect a matching caller or hook, not just documentation comments.

Each supplied layer has a separate label and hit total. **No layer is declared the winner.** Check actual mount order and enabled mods before calling a candidate active. Normal/existing examples are navigation leads, not proof of compatibility or reuse rights. No matching lines (exit 1) is not proof the API is absent from the game; native globals can lack a Lua definition. Errors or incomplete searches return 2: narrow the source tree or file and retry. Output is bounded per source; long lines are clipped. Pass ordinary trusted game source snapshots, not arbitrary enormous archives. The script does not read logs, profiles, installed DLLs or network data.
