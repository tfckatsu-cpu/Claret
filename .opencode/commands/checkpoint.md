---
description: Rewrite the local stage status in its established format and size limit
---

Update `Stage/stage-1-status.md` using its established format. Rewrite the file; never append. Keep the whole file under ~5000 characters. Optional focus: $ARGUMENTS

- Keep the existing sections: intro with working mods and versions, `## Последние изменения`, `## Проверки, ожидающие FAF`, `## Открытые вопросы`, and `## Передача сессии (handoff)` if it exists.
- Use the current code and `git status --short` for facts. Do not re-read the whole research archive or unrelated `Context/` files.
- Keep only the latest changes and pending items. Preserve a handoff section verbatim unless the task state actually changed.
- Add at most 2–3 lines to the stage archive (`Stage/stage-1-research.md`): date, what changed, decision.
- Do not modify mod code or tracked documentation. Do not audit documentation freshness.
