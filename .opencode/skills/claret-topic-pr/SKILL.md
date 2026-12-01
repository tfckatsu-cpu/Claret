---
name: claret-topic-pr
description: Prepare or, after explicit approval, open a scoped GitHub PR into main for Claret Core, UI, Hotbuild, QoL, Cinema, or shared docs and tooling.
---

# Claret Topic PR

## Plan (default, read-only)

1. Follow the repository's `AGENTS.md` and `Context/release-checklist.md`. Use `claret-git-workflow` for any approved mirror sync or release preparation. Invoking this skill does not approve any write.
2. Group by one coherent change. Tracked mod code lives in `mods/ClaretCore`, `mods/ClaretUI`, `mods/ClaretHotbuild`, `mods/ClaretQoL`, and `mods/ClaretCinema`. Include relevant tests, docs, and manifest changes. Keep separate docs or tooling work separate. Check actual dependencies and UID changes: keep inseparable changes together, or merge the prerequisite first and recheck. Do not silently drop dependencies to create a one-mod PR.
3. Use `git status --short --branch`, `git log --oneline <base>..<head>`, and `git diff --name-status <base>...<head>` plus the relevant diff. Check the entire candidate PR, not just the tip or a path-filtered diff. Treat cached `origin/*` refs as local evidence only. Working-tree changes are not part of the PR until committed. Block publication if the comparison contains unrelated files or commits.
4. Propose a title such as `Hotbuild: select engineers once per press` or `Hotbuild + QoL: preserve the Ctrl-Move contract`. Give the proposed `head → main`, included and excluded changes, dependencies, checks run, what is still unverified, and blockers. Exclude private notes, local tools and scratch artifacts, caches, and credentials from both the diff and the PR body.

## Branch policy

- While project rules require `dev`, do not create or switch to a topic branch. Publish `dev → main` only if its **whole** comparison matches one approved scope and the existing rules are met. Otherwise return the PR draft text and a proposed split, not a push.
- Once the owner has explicitly approved the migration and project rules permit it, use a short-lived branch per change, such as `topic/hotbuild-engineer-selection`, from current `origin/main`. Do not reuse a permanent branch per mod. Keep a dirty checkout untouched; use a separate worktree for approved preparation when needed. Never push directly to `main`, rewrite history, merge, or delete branches as part of this skill.

## Publish only on explicit approval

1. Get separate approval for local preparation if it needs branch creation, sync, staging, or a commit. Stage only agreed paths or hunks. Check the candidate as it will be merged into the current base; a three-dot diff does not prove compatibility. Follow the release checklist, including local checks and the user's FAF confirmation for the actual candidate when shipped mods change. A draft PR does not waive these checks.
2. Before asking to publish, verify the live repository and exact base and head refs/SHAs (including whether the remote head exists), and check GitHub for open PRs from that head **before any push**. A push can update an existing PR even without calling `gh pr create`. If there is exactly one matching open PR into `main`, name it and show the proposed update; never open a duplicate or edit its metadata implicitly. Stop at the draft if any of this cannot be verified, if several PRs would be updated, or if an existing PR targets another base.
3. Show the exact candidate SHA, repository, branch, title/body for a new PR, checks, and whether the action will open or update a PR. Ask for explicit approval of the relevant remote actions. Recheck live refs and PR state immediately before writing; if anything changed, stop and request fresh approval. Push normally to the explicit approved ref, never force. Before creating a new PR, confirm the remote head now equals the approved candidate, the base is unchanged, and no open PR has appeared.
4. For a new PR, use authenticated `gh pr create --repo <owner/repo> --base main --head <remote-branch> --draft --title <approved-title> --body <approved-body>` (draft by default) or an equivalent approved GitHub integration. If GitHub access or the required tool is unavailable, stop **before pushing** and give the draft. If creation fails after a successful push, report the published branch and failure; do not retry blindly, delete the branch, or switch accounts. Report the PR URL and whether it was created or updated.
