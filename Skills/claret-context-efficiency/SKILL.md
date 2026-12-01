---
name: claret-context-efficiency
description: Batch tool calls with Code Mode, filter large outputs, and brief subagents with only task-specific context and paths. Use when a task involves many files, long logs, or delegation.
---

# Claret: context efficiency

## Code Mode

When Code Mode is available, use `functions.exec` / `execute` to batch independent calls and filter large results. Use direct tools for a single simple action.

- Combine independent calls with `Promise.allSettled`; run dependent calls in order.
- Discover tools with the catalog search (`tool_search` / `search`) and check the argument schema before calling.
- Filter inside the JavaScript block: return errors, relevant excerpts, and `path:line` references — not raw output.
- Keep correctness and completeness when reducing output. Return raw output only when the user asks for it.

## Do not reload what is already known

- `Context/` is authoritative. `KnowledgeBase/` is a derived, standalone copy with no authority of its own. If they disagree, follow `Context/` and update the owner document.
- Read `Context/README.md` once per task to pick one or two owner documents. Do not read the folder sequentially.
- Never read `Stage/stage-1-research.md` whole: search by topic and read one section.
- `native-key-actions.md` and `compiled-lua.txt` are data files: search by key, never read whole.
- If the same fact was already confirmed earlier in the session, reuse it instead of re-researching.

## Subagent briefs

Pass a self-contained, minimal brief: exact paths, permitted scope, constraints, and the required output shape. Do not paste the parent conversation or whole documents. Ask for findings with `path:line` evidence, confirmed facts vs assumptions, limitations, and next steps. Verify and integrate the result yourself.
