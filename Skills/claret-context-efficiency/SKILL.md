---
name: claret-context-efficiency
description: Batch independent tool calls when supported, filter large outputs, and brief subagents with only task-specific context and paths. Use when a task involves many files, long logs, or delegation.
---

# Claret: context efficiency

## Tool calls

Use a direct call for one simple action. When available, use the tool’s own batching or a harness wrapper for independent reads.

- Run dependent calls in order and retain errors from independent calls.
- Discover the current tool and check its argument schema. Do not assume a particular tool name or execution facility exists.
- Filter at the source when you can; return errors, relevant excerpts and `path:line` references. Preserve enough surrounding evidence to interpret them.
- Keep correctness and completeness when reducing output. Return raw output only when the user asks for it.

## Do not reload what is already known

- For Claret use the [maintainer map](../../Context/README.md) once, then search the relevant heading or symbol. For other mods use the standalone [public guide](../../KnowledgeBase/README.md). Verify disputed facts in the target source.
- Never read `Stage/stage-1-research.md` whole: search by topic and read one section.
- `native-key-actions.md` and `compiled-lua.txt` are data files: search by key, never read whole.
- If the same fact was already confirmed earlier in the session, reuse it instead of re-researching.

## Subagent briefs

Follow [delegation rules](../../AGENTS.md#delegation). Pass only the task-specific evidence the agent needs. Avoid duplicate work unless explicitly doing an independent check.
