# Developing Claret with AI

For a separate FAF mod, copy the [standalone guide](KnowledgeBase/README.md). For Claret, start your assistant in the checkout root. [AGENTS.md](AGENTS.md) defines project boundaries. Open the relevant implementation directly or use the [maintainer map](Context/README.md) to find it.

## Choose a workspace

| Situation | Where to work | What can be verified |
|---|---|---|
| Contributor with a clean clone | Inspect release mirrors in `mods/`. Edit authorized project files such as documentation and tests. For a mod fix, identify the affected paths and propose a patch for the maintainer to apply to working originals. | Use `--target repo` with this checkout's tests. No FAF installation or private files are required. |
| Maintainer with installed mods | Edit authorized originals in `../mods/` beside the primary checkout. Keep release mirrors separate until [approved sync](Context/release-checklist.md#5-sync-originals--mirrors). | Run `--target live` from the primary checkout. Check the loaded build for in-game observations. |

Never overwrite an installed original with a repository mirror. The presence of a sibling folder does not authorize edits. For an issue report, include the component, build if known, reproduction steps, expected result and what must stay unchanged.

## Check a change

Install the [pinned dependencies](Context/testing.md#run-from-a-clean-clone) once. For documentation or workflow changes run `node Tests/check-docs.cjs`. For code, pick a [focused test](Context/testing.md#find-the-first-regression-test) and expand coverage for affected components. Use the [release checklist](Context/release-checklist.md) for a shipped candidate.

State which tree you checked, what passed or failed, and what still needs FAF. Give a short continuation summary in chat when requested.

## Optional OpenCode setup

OpenCode discovers the three [project skills](.opencode/skills) from the checkout root and its mod subdirectories. Keep shared skills under this project-discovered directory, not a path relative to the starting directory. In another client, open the linked skill directly; the former `Skills/claret-project/SKILL.md` URL is a pointer, not a second skill. No particular model or agent is required for ordinary work.

- Use the default agent for focused tasks. Select [claret-orchestrator](.opencode/skills/claret-orchestrator/SKILL.md) for independent work or a separate review. Its read-only roles can inspect a supplied diff and evidence.
- Use [claret-project](.opencode/skills/claret-project/SKILL.md) for FAF diagnosis and [claret-topic-pr](.opencode/skills/claret-topic-pr/SKILL.md) for branch selection or publication.
- OpenCode loads optional [local instructions](https://opencode.ai/docs/instructions/) from `Context/.local/maintainer.md` when present. Keep personal preferences and the maintainer's explicit local scope there. Other clients can read the file directly in a trusted checkout.
- To [choose a model for each role](https://opencode.ai/docs/agents/), put only the desired `agents.<id>.model` settings in the ignored root `opencode.json`. [OpenCode merges configuration](https://opencode.ai/docs/config/) with the shared role definitions. Neither local file belongs in a PR.

## Examples from the project

| Task | Local result | In-game evidence |
|---|---|---|
| Diagnose startup freezes | A model of MAUI reproduced a circular layout dependency in starting-position markers. The patch initialized their geometry before rendering. | The startup log still showed 48 layout warnings after the patch. The source of the remaining warnings and the cause of the freezes were unresolved. |
| Improve engineer markers under load | A 600-engineer fixture checked that the optimized overlay bounded position queries and stopped querying fully faded markers. | The user confirmed the build generally. The project had no frame-time measurements to quantify the improvement. |
| Show readable build-key labels | Tests verified that a construction tile displayed one physical key and used its color to convey the modifier. Full chords remained available in the label data. | The tests covered label generation and integration with the mock key-label hook. Visual confirmation required FAF. |

Use short, redacted extracts when sharing evidence. A build stamp, a test name, and the relevant warning are usually enough to document a result.
