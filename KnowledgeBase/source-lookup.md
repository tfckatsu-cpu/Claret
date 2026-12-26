# Find a stock implementation before writing another one

**Web only?** Follow the [task index](README.md#task-routes) to one stock example or open the [FAF 3841 source](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515). A GitHub file's **Raw** view works without a clone. Verify a definition and one real caller in a named revision; if you can't read the file, don't infer the API from a README.

**Local target?** [faf_source.py](faf_source.py) reads a ZIP-compatible archive (including `lua.nx2`) or a loose tree one directory above `lua/`. Use the source from the launcher's data directory or a known checkout, not a similarly named archive from an old game. Python 3.9+ standard library only. It doesn't fetch, extract, write files or launch the game. On Windows replace `python3` with `py -3` (or an existing `python`). Run from this guide's folder; replace the example source names with real paths.

## Check the layer, then the code

```text
python3 faf_source.py -s "lua.nx2" info
python3 faf_source.py -s "lua.nx2" find AddBeatFunction --path lua/ui/game/gamemain.lua --limit 3
```

`info` reports literal declarations and line numbers from that layer's `lua/version.lua`, not a running engine version or a Git checkout's HEAD. Upstream [3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/version.lua) declares a numeric version but leaves its channel and commit unknown; [deployment](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/.github/workflows/deploy-faf.yaml) can stamp them. An unsupported header, missing file or literal `unknown` is not a reason to guess.

`find` ranks literal identifier matches as possible definitions, calls and references, not parsed signatures. Within each rank it sorts by case-insensitive virtual path and numeric line before applying the limit, reserving one caller when possible. A long result shows an excerpt around the ranked literal; use its path and line to inspect the full source. Drop `--path` if the file is unknown; use `--contains` for a case-insensitive identifier fragment. Comments, strings, and inactive hooks can match. For loose source, the editor's exact-symbol search works too.

## More than one source

```text
python3 faf_source.py -s "lua.nx2" -s "game-source" locate lua/ui/game/minimap.lua
python3 faf_source.py -s "game-source" read lua/ui/game/minimap.lua --line 1 --count 12
```

`locate` compares that exact virtual path in each named layer: `S1`, `S2`, etc. are in **input order, not mount priority**. It reports file size and SHA-256 without dumping the code. Equal fingerprints mean you need read only one copy; different ones mean you need the mount configuration, not the newest timestamp. Use `read` on the chosen layer and line returned by `find`. Supply virtual paths without a leading slash; matching is case-insensitive.

Lookup compares literal paths only: a replacement bundle can keep conditional copies under `files/<id>/lua/` and list them in `manifest.txt`; a miss at `lua/…` does not rule out an override, so check that bundle's manifest and loader separately.

A [development init](https://faforever.github.io/fa/development/setup) can mount loose files and other archives. An enabled mod can also hook a file even if there's only one direct copy. Check the actual init/mount configuration and relevant enabled hooks before identifying a runtime source. If that evidence isn't available, report candidate sources rather than claiming a winner.

Exit 0 = at least one match (a numeric version literal for `info`); 1 = no match in the supplied layers/window; 2 = invalid input or incomplete inspection, including ambiguous duplicate virtual paths. An incomplete layer emits a diagnostic, not partial matches or counts; complete sibling layers may still report results, and the overall exit remains 2. Use trusted game snapshots; limits bound the number of entries visited, single-file size and bytes read. Narrow to a file or smaller tree if a broad search hits a limit. No match doesn't prove an API is absent: engine globals may have no Lua definition.
