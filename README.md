# Claret — FAF UI mods and modding knowledge base

**Want your own FAF UI mod?** Describe the feature and name the target game build if known. The [standalone FAF guide](KnowledgeBase/README.md) is optional reference material, not a required workflow. No Claret installation, project knowledge or shared framework is needed.

For an unfamiliar stock API, check its definition and a real caller in the target FAF source. Use your editor, [source lookup CLI](KnowledgeBase/source-lookup.md), or pinned source links as convenient. A named upstream revision is not proof of the installed build.

**Already have a mod to test?** [First Windows check: UID + folder → JSON and a screenshot](KnowledgeBase/first-check.md). From `KnowledgeBase/`, start with the optional `py -3 -I -B faf_run.py doctor` or [an approved bundled Python](KnowledgeBase/first-check.md#python-on-windows). The built-in `--quick` skirmish checks activation and HUD readiness **without searching for replays**. Launch only when authorized; use private output and share only inspected evidence.

| Start here | What you’ll find |
|---|---|
| [Build a standalone mod](KnowledgeBase/README.md) | Source-first guidance, LuaPlus traps and [optional topic routes](KnowledgeBase/README.md#task-routes) |
| [Develop Claret](DEVELOPING.md) | Claret's worktree, evidence requirements, [FAF diagnosis skill](.opencode/skills/claret-project/SKILL.md), and [maintainer reference](Context/README.md) |
| [Core](mods/ClaretCore/README.md) · [Hotbuild](mods/ClaretHotbuild/README.md) · [Claret UI](mods/ClaretUI/README.md) · [QoL](mods/ClaretQoL/README.md) · [Cinema](mods/ClaretCinema/README.md) · [Hardcore](mods/ClaretHardcore/README.md) | The DPG clan's mods, features, and setup |
| [Credits](Credits%20and%20more/CREDITS.md) | Contributors, artwork, and references |

Optional reading: [KnowledgeBase study methods and observed results](Experimental/KnowledgeBase-study/README.md). It is a record of experiments, not a prerequisite or a claim of general speed, quality or token savings.

The mod folders are release mirrors, not dependencies of the guide. For offline use copy `KnowledgeBase/` and keep the original [licence notice](LICENSE) beside its files (for example as `LICENSE.faf-guide`); retain applicable third-party notices without replacing your own project’s licence. Claret-specific APIs and workflows belong in the maintainer reference. Check game behaviour in the target FAF/ReUI build, not only in a local test.

Original source code owned by Claret's author is available under the [MIT License](LICENSE).
See the [credits](Credits%20and%20more/CREDITS.md) for third-party code, assets, and their license status.
