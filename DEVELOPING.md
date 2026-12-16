# Developing Claret with AI

This is the workflow for **changing Claret**. If you are building a different FAF mod, use the [public modding guide](KnowledgeBase/README.md) instead.

## Start a task

1. State the affected mod and build, the scenario, the expected result, and what must not change.
2. Read [AGENTS.md](AGENTS.md), then pick one or two owner pages from the [maintainer reference](Context/README.md). Local `Stage/` notes, when available, record unfinished work and pending FAF checks; they are not required for reading the project.
3. Identify the tree before editing. Working mods are in the sibling `../mods/` directory; the repository's `mods/` contains release mirrors. Use [`--target repo`](Context/testing.md#run-from-a-clean-clone) to check a clone without installed mods, and `--target live` to check working builds.
4. Inspect the relevant entry point and keep the change in scope. Preserve saved data and binding IDs.
5. Run focused tests, then verify rendering, input, or real command behavior in FAF where relevant. Report which tree and build were tested, what the local run proved, and what remains unverified.

## Start the assistant at the project root

For OpenCode, launch from the Claret checkout root: the configured `./Skills` path resolves from its working directory ([OpenCode skill discovery](https://opencode.ai/docs/skills/)). On a new installation, verify that it lists the needed skill by ID before relying on auto-loading. On other tools, open the relevant [project skill](Skills) by file when requested. A static docs check cannot prove the installed assistant loaded it.

Keep root instructions small and load topic sections on demand. A new task does not need the previous handoff. Cross-tool discovery differs between [OpenCode](https://opencode.ai/docs/instructions/) and [Codex](https://learn.chatgpt.com/docs/agent-configuration/agents-md); keep mandatory write boundaries at the root.

## Finish or resume

Run [documentation checks](Context/testing.md#documentation-checks) after changes to guidance, skills or commands. In OpenCode, use `/checkpoint` when done, `/handoff` for unfinished work and `/resume` to continue that explicit brief. These are prompt templates, not automatic session hooks. If unavailable, follow their [checkpoint](.opencode/commands/checkpoint.md), [handoff](.opencode/commands/handoff.md) or [resume](.opencode/commands/resume.md) instructions directly. A fresh clone needs no private status.

## Examples from the project

| Task | Local result | In-game evidence |
|---|---|---|
| Diagnose startup freezes | A model of MAUI reproduced a circular layout dependency in starting-position markers. The patch initialized their geometry before rendering. | The startup log still showed 48 layout warnings after the patch. The source of the remaining warnings and the cause of the freezes were unresolved. |
| Improve engineer markers under load | A 600-engineer fixture checked that the optimized overlay bounded position queries and stopped querying fully faded markers. | The user confirmed the build generally. The project had no frame-time measurements to quantify the improvement. |
| Show readable build-key labels | Tests verified that a construction tile displayed one physical key and used its color to convey the modifier. Full chords remained available in the label data. | The tests covered label generation and integration with the mock key-label hook. Visual confirmation required FAF. |

Use short, redacted extracts when sharing evidence. A build stamp, a test name, and the relevant warning are usually enough to document a result.
