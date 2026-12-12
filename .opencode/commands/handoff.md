---
description: Save one unfinished Claret task with a single next action
---

Optional focus: $ARGUMENTS. Read the local `Stage/stage-1-status.md` and verify the relevant files and build. Use Russian. Edit only this ignored status file. Do not create a Stage folder in a clean clone; give the brief in chat if local notes are unavailable.

This is the canonical handoff format. Include exactly one section with these six bullets in order, one line per bullet. Replace every placeholder with evidence or `нет`; the objective and action must be concrete.

```text
## Передача сессии (handoff)

- Цель и требования: <one unfinished user task and its constraints>
- Прогресс и изменённые файлы: <progress; changed paths or none>
- Подтверждённые выводы и решения: <build, evidence and decisions>
- Не повторять: <failed approaches and restrictions>
- Ожидающие проверки и открытые вопросы: <remaining checks or blockers>
- Следующее действие: <one concrete step to take next>
```

Replace the previous section, never append a second one. Preserve unrelated pending work under the appropriate status headings. Do not treat other open questions as instructions. Keep the whole status under 5,000 characters. Run `node Tests/check-docs.cjs --target live` from the project root and report the size and result, including any inability to verify.
