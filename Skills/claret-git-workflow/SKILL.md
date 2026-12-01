---
name: claret-git-workflow
description: Sync Claret mod mirrors, commit and push only after the user confirms in-game verification. Use only for release or git tasks, not for ordinary editing.
---

# Claret: git and release

Load this skill only when the user asks to sync, commit, push, or release.

- Working originals: `../mods/ClaretCore/` and `../mods/ClaretHotbuild/`; include `../mods/ClaretUI/` when the current stage status lists it as a working mod. The `mods/` folders inside the repository are tracked mirrors. Never copy a mirror back over an original.
- Work on `dev` only. Never commit to `main`, force-push, or open a PR without an explicit request.
- Wait for the user's confirmation that changes work in FAF. Without it, do not sync, commit, or push, except for an explicitly requested checkpoint.
- After confirmation, list only the relative paths changed in this task and run from the repository root:
  `powershell -NoProfile -File .\Tools\Sync-ClaretMods.ps1 -Mod <ClaretCore|ClaretHotbuild|ClaretUI> -Paths '<path1>','<path2>'`
- Review `git diff` and `git status`; stage only the current task's files; create one descriptive commit; then `git push origin dev`.
- Keep `Context/sources/`, `.tools/`, credentials, caches and temporary files out of commits.
- Full version and release rules: `Context/release-checklist.md`.
