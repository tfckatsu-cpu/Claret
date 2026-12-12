---
description: Refresh the local Claret status and retire completed handoffs
---

Optional focus: $ARGUMENTS. Update local notes only. If `Stage/stage-1-status.md` is absent, give a short summary in chat instead of creating private files.

1. Re-read the current status to preserve concurrent work. Check the relevant working `Main.lua`, `mod_info.lua`, changed files and `git status --short` when available. Separate prior observations from new checks. A build change invalidates old test claims for the new build.
2. Rewrite the status in Russian, under 5,000 characters. Start with the target FAF/ReUI builds and one `Рабочие версии:` line with semicolon-separated entries, e.g. ``Core 0.10.44 (`claret-core-005`)``. Keep `## Последние изменения`, `## Проверки, ожидающие FAF` and `## Открытые вопросы` separate.
3. Remove the handoff for a completed or cancelled task. If work is unfinished, use the [handoff format](handoff.md). Preserve an unrelated active brief only after checking that it still applies. Repair an incomplete brief from confirmed evidence or move it to open questions; never invent the next step or keep a stale brief verbatim.
4. Add at most 2–3 short lines to the local `Stage/stage-1-research.md` if available (date, change, decision). Never read it whole. Do not edit shipped code or tracked docs during checkpoint.
5. Run `node Tests/check-docs.cjs --target live` from the project root. Report any validation gap. Skip the local check in a clean clone.
