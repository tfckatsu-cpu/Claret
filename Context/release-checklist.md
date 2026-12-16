# Release checklist

Use for every task that changes shipped mod files. Docs-only changes skip mod versioning, FAF verification, and mirror sync; the branch, approval, and publication rules still apply.

## 1. Scope

- List the relative paths changed in this task only. Do not mix unrelated work.
- No external runtimes, no game-file changes, no simulation changes (`ui_only = true`).

## Branch and PR policy

- `main` is the only permanent branch and the target for PRs. Do not write to `main` directly or use `dev` for new changes.
- Keep at most one open PR per component. Use branches such as `component/ui/mex-overlays`: `component/<id>/<slug>`, where `<id>` is `core`, `ui`, `hotbuild`, `qol`, `cinema`, `hardcore`, or `shared` (cross-project docs/tooling only) and the slug is lowercase kebab case.
- If an unambiguous open same-repository PR covers the component, append approved commits to its latest head. Create another branch from current `origin/main` only when there is no overlapping open PR. Do not overwrite or reset an existing branch.
- Use `component/integration/<slug>` when components must land together (for example, a changed API or dependency UID). Record the covered components as `Components: core, hotbuild` in the PR body, and resolve any overlap with an open PR before publishing. See the `claret-topic-pr` skill for selection and publication checks.
- Cinema and Hardcore pin the Core UID. When that UID changes, include both dependent manifests in the integration review and check the exact snapshot with all six mirrors present.

## 2. Version identity (when mod code changes)

| File | Field |
|---|---|
| `Main.lua` | `Version` (`x.y.z`); where used, `BuildStamp` (`YYYYMMDD-N`, next build number) |
| `mod_info.lua` | Increment the integer `version` separately; match `ReUI = '<Mod>=<Version>'` to `Main.lua` |
| `README.md` | heading version |

- Core and Hotbuild versions are independent; Hotbuild requires `ClaretCore >= <current Core>`.
- The [runner](testing.md#static-checks-fail-before-any-test-runs) cross-checks the three `x.y.z` values. It cannot infer the latest published Vault integer, approve a UID change or verify that a build stamp is newer. Check [dependent manifests](dependency-map.md#claret-edges-current) separately.
- Do not create or update a changelog in a working mod or its tracked mirror. Record changes in the commit and pull request.

### FAF Mod Vault updates

- For a new version of an already published mod, keep the published `name` exactly and set `version` to an integer above the latest published version. Assign a fresh `uid` in the working `mod_info.lua` as part of the version bump so the build can be uploaded directly. For Claret Hotbuild, use `claret-hotbuild-<version>` with at least three digits, for example `claret-hotbuild-087` for version 87. Use a fresh UID if that value is already taken.
- Check references to the outgoing UID, including UID-based dependencies and load-order declarations. Keep profile keys and bind IDs stable. Report the upload folder and new UID to the user.
- The `claret-release-dependencies` test checks current manifest dependencies; `claret-qol-ownership` checks the prepared QoL/Hotbuild identities and actual Ctrl contract. These checks do not replace testing installed Vault versions, upgrade ordering, or FAF loader behavior.
- Hotbuild's `CtrlSelectionContract = 1` is a compatibility promise, not a release number: `ContextActions.Execute(action, context, bindingId)` remains hookable for the keyboard fighter/gunship selectors and Runtime marks replaced Move commands. Change the contract only with a coordinated QoL change and tests. QoL accepts historical 105–107 explicitly and otherwise requires this raw exported contract; older published QoL still needs an update for newer Hotbuild.
- [FAF 3840 manifest guidance](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L39-L73) (source checked 2026-12-16). Confirm the target Vault release and current client rules before upload.

## 3. Local checks

- For every candidate, including docs-only changes, run `node Tests/check-docs.cjs --target repo` on the prepared snapshot. Include required skills, commands, helpers and fixtures. A clean local workspace check alone cannot detect an omitted file in a PR.
- Focused: `node Tests/check-core.cjs --target live --only <pattern>` from the primary checkout. The `live` runner resolves `../mods/` relative to the checkout; do not use it from an unrelated worktree.
- Full: `node Tests/check-core.cjs --target live --quiet` on the working mods, and `node Tests/check-core.cjs --target repo --quiet` on the exact prepared PR snapshot. See [runner setup](testing.md). Both must be green for shipped changes.
- Static checks run first: `#`, `continue`, localization parity, Core↛Hotbuild, version identity.

## 4. In-game verification (user)

- The user runs the build and confirms the change. Record the loaded build, scenario, observed result and limits in [FAF verification by build](faf-checks.md#recording-a-result).
- No sync or commit before this confirmation, unless the user explicitly asks for a checkpoint.

## 5. Sync originals → mirrors

From PowerShell at the component branch checkout or linked worktree root:

```powershell
.\Tools\Sync-ClaretMods.ps1 -Mod ClaretUI -Paths @('Main.lua', 'README.md') -WhatIf
```

- Review the **whole-file** diff with the original for each approved path; do not copy unrelated live edits. Remove `-WhatIf` only to perform the approved copy. The script reads originals beside the primary checkout and writes mirrors only in the invoking checkout; it stops on conflicts and checks SHA-256.
- The script validates the component against `-Mod` locally, not against GitHub PRs. For integration pass the approved full list to each invocation, e.g. `-CoveredMods @('ClaretCore', 'ClaretHotbuild')`. This argument is only for integration branches. `shared`, `main`, `dev`, and detached HEAD cannot sync mod mirrors.
- Deletions are not synced: with explicit approval, remove the mirror file with `git rm` in the same commit and mention it.
- Never copy a mirror back over an original.

## 6. Review, commit, and publish

- `git status` and `git diff` — only task files staged.
- Use a descriptive commit for each approved task. Review the entire PR comparison against current `main`, not just the new commit.
- Publish only the explicitly approved commit/ref to the agreed component branch after checking the live PR and refs. Never force-push or push directly to `main`. PR creation, publication, and merge are not implied by approval to prepare changes.

## 7. Close the task

- When local notes exist, use [checkpoint](../.opencode/commands/checkpoint.md) or [handoff](../.opencode/commands/handoff.md) to record results and pending work.
- Update the owner document in `Context/` if behaviour changed; move superseded text to `Context/.local/history/`.

## Rollback

- A Git revert requires an approved commit on the component branch. It changes the mirror only. Never copy a mirror over a working mod, even for one file.
- For a working rollback, inspect newer edits and apply only the agreed inverse change to the original. Test and confirm it before any approved original-to-mirror sync. Report remaining differences; do not resync a reverted change back into the release.
