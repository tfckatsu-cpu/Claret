# Claret — FAF UI mods and modding knowledge base

**Want your own FAF UI mod?** Send an assistant this link and one sentence about what you want to see or do in game. No Claret install or project knowledge required.

**Have a mod to test?** [First Windows check: UID + folder → JSON and a screenshot](KnowledgeBase/first-check.md). From `KnowledgeBase/`, use `py -3 -I -B faf_run.py doctor` or [an approved bundled Python](KnowledgeBase/first-check.md#python-on-windows). The built-in `--quick` skirmish checks activation and HUD readiness **without searching for replays**. Try the included panel before building a launcher or writing a scenario.

**For the assistant with local FAF source:** use the [source lookup](KnowledgeBase/faf_source.py) instead of extracting archives. From the repository root, replace `lua.nx2` with your archive or the directory above `lua/`. Windows (Python 3.9+):

```text
py -3 KnowledgeBase/faf_source.py -s "lua.nx2" info
py -3 KnowledgeBase/faf_source.py -s "lua.nx2" find AddBeatFunction --path lua/ui/game/gamemain.lua --limit 3
```

On Linux/macOS use `python3`. Use your task's symbol and file; omit `--path` and its argument if the file is unknown. [Compare overlapping copies](KnowledgeBase/source-lookup.md) rather than assuming which file FAF loaded.

**Only a browser?** Open one [task route](KnowledgeBase/README.md#task-routes). If that's blocked, here is the same lookup without Python: the [FAF 3841 definition](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L820) and [caller](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L337) of `AddBeatFunction` ([raw file](https://raw.githubusercontent.com/FAForever/fa/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua)). Name the revision you could read, not an assumed installed build.

| Start here | What you’ll find |
|---|---|
| [Build a standalone mod](KnowledgeBase/README.md) | Find one stock API and its caller on the target build; read only the topic you need |
| [Develop Claret](DEVELOPING.md) | Claret's worktree, evidence requirements, [FAF diagnosis skill](.opencode/skills/claret-project/SKILL.md), and [maintainer reference](Context/README.md) |
| [Core](mods/ClaretCore/README.md) · [Hotbuild](mods/ClaretHotbuild/README.md) · [Claret UI](mods/ClaretUI/README.md) · [QoL](mods/ClaretQoL/README.md) · [Cinema](mods/ClaretCinema/README.md) · [Hardcore](mods/ClaretHardcore/README.md) | The DPG clan's mods, features, and setup |
| [Credits](Credits%20and%20more/CREDITS.md) | Contributors, artwork, and references |

The mod folders are release mirrors, not dependencies of the guide. For offline use copy `KnowledgeBase/` and keep the original [licence notice](LICENSE) beside its files (for example as `LICENSE.faf-guide`); retain applicable third-party notices without replacing your own project’s licence. Claret-specific APIs and workflows belong in the maintainer reference. Check game behaviour in the target FAF/ReUI build, not only in a local test.

Original source code owned by Claret's author is available under the [MIT License](LICENSE).
See the [credits](Credits%20and%20more/CREDITS.md) for third-party code, assets, and their license status.
