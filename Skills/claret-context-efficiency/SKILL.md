---
name: claret-context-efficiency
description: Batch tool calls with Code Mode, filter large outputs, and brief subagents with only task-specific context and paths. Use when a task involves many files, long logs, or delegation.
---

# Claret: context efficiency

## Code Mode

Use `execute` for tools in the Code Mode catalog. Use the harness's parallel wrapper for independent direct tools, and a direct call for a single simple action.

- Combine independent calls with `Promise.allSettled`; run dependent calls in order.
- Discover catalog tools with `search` and check the argument schema before calling. Do not call direct tools through Code Mode.
- Filter inside the JavaScript block: return errors, relevant excerpts, and `path:line` references — not raw output.
- Keep correctness and completeness when reducing output. Return raw output only when the user asks for it.

## Do not reload what is already known

- For Claret use the [maintainer map](../../Context/README.md) once, then search the relevant heading or symbol. For other mods use the standalone [public guide](../../KnowledgeBase/README.md). Verify disputed facts in the target source.
- Never read `Stage/stage-1-research.md` whole: search by topic and read one section.
- `native-key-actions.md` and `compiled-lua.txt` are data files: search by key, never read whole.
- If the same fact was already confirmed earlier in the session, reuse it instead of re-researching.

## Subagent briefs

Follow [delegation rules](../../AGENTS.md#delegation). Pass only the task-specific evidence the agent needs. Do not duplicate its work while it runs.
