# Claret — FAF UI mods and modding knowledge base

**Want your own FAF UI mod?** Send an assistant this link and one sentence about what you want to see or do in game. No Claret install or project knowledge required.

**For the assistant with local FAF source:** use the [source lookup](KnowledgeBase/faf_source.py) instead of extracting archives. From the repository root, replace `lua.nx2` with your archive or the directory above `lua/`. Windows (Python 3.9+):

```text
py -3 KnowledgeBase/faf_source.py -s "lua.nx2" info
py -3 KnowledgeBase/faf_source.py -s "lua.nx2" find AddBeatFunction --path lua/ui/game/gamemain.lua --limit 3
```

On Linux/macOS use `python3`. Use your task's symbol and file; omit `--path` and its argument if the file is unknown. [Compare overlapping copies](KnowledgeBase/source-lookup.md) rather than assuming which file FAF loaded.

**Only a browser?** Open one [task route](KnowledgeBase/README.md#task-routes). If that's blocked, here is the same lookup without Python: the [FAF 3841 definition](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L820) and [caller](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L337) of `AddBeatFunction` ([raw file](https://raw.githubusercontent.com/FAForever/fa/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua)). Name the revision you could read, not an assumed installed build.

**Test the mod in game** with an approved [offline skirmish or replay](KnowledgeBase/replay-runner.md). The Windows CLI stages a disposable profile and returns JSON checks, geometry and real screenshots. Start with `py -3 -B KnowledgeBase/faf_run.py --help`. Use `--skirmish SCMP_036` for player UI, try the [factory and chat scenarios in one game](KnowledgeBase/replay-runner.md#two-stock-scenarios-in-one-game) or [check a replay](KnowledgeBase/smoke-evidence.md) for observer UI. [Inspect the rendered result](KnowledgeBase/visual-testing.md) or give the user the crops.

| Start here | What you’ll find |
|---|---|
| [Build a standalone mod](KnowledgeBase/README.md) | Find one stock API and its caller on the target build; read only the topic you need |
| [Develop Claret](DEVELOPING.md) | Claret's worktree, evidence requirements, and [maintainer reference](Context/README.md) |
| [Core](mods/ClaretCore/README.md) · [Hotbuild](mods/ClaretHotbuild/README.md) · [Claret UI](mods/ClaretUI/README.md) · [QoL](mods/ClaretQoL/README.md) · [Cinema](mods/ClaretCinema/README.md) · [Hardcore](mods/ClaretHardcore/README.md) | The DPG clan's mods, features, and setup |
| [Credits](Credits%20and%20more/CREDITS.md) | Contributors, artwork, and references |

The mod folders are release mirrors, not dependencies of the guide. For offline use copy just `KnowledgeBase/`. Claret-specific APIs and workflows belong in the maintainer reference. Check game behaviour in the target FAF/ReUI build, not only in a local test.

Original source code owned by Claret's author is available under the [MIT License](LICENSE).
See the [credits](Credits%20and%20more/CREDITS.md) for third-party code, assets, and their license status.
