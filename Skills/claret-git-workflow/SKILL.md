---
name: claret-git-workflow
description: Prepare Claret mirror syncs and approved commits or pushes on component branches. Use only for release or git tasks, not for ordinary editing.
---

# Claret: git and release

Load this skill only when the user asks to sync, commit, push, or release.

- Follow `Context/release-checklist.md` for branch names, checks, and release rules. Use `claret-topic-pr` to identify the one open same-repository PR for the component, or to prepare a new branch from current `origin/main` if none overlaps. Do not use `dev` for new work.
- Originals are in `../mods/` beside the primary checkout; release mirrors are in `mods/` of the invoking checkout. Check the supported components in `Tools/Sync-ClaretMods.ps1`; working-only mods cannot be synced through another component. Never copy a mirror back over an original. For shipped changes wait for the user's FAF confirmation before sync or commit, except for an explicitly requested checkpoint.
- Review and list the exact files first, including the full original-to-mirror diff for every path. Preview from PowerShell in the selected checkout: `.\Tools\Sync-ClaretMods.ps1 -Mod ClaretUI -Paths @('Main.lua', 'README.md') -WhatIf`. For integration add the approved list with `-CoveredMods`. Then perform only the approved copies and deletions.
- Review `git diff` and `git status`; stage only agreed paths or hunks. Commit only with user confirmation and follow the PR skill before requesting any remote write. Do not commit or push to `main`, force-push, or implicitly open/update/merge a PR.
- Exclude private `Stage/`, `Context/.local/`, `Context/sources/`, `.tools/`, credentials, caches and temporary files.
