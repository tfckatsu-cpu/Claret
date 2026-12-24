# Release checklist

For routine edits use [focused checks](testing.md#find-the-first-regression-test). For a local commit on an agreed branch use [local commits](#local-commits). For branch selection and publication use the [PR workflow](../.opencode/skills/claret-topic-pr/SKILL.md). The release steps apply to shipped mod changes. Docs-only work skips mod versioning, FAF verification and sync.

## Local commits

- Verify the repository, current branch, status and diff. Stop on an unexpected branch or detached HEAD. On an already agreed component branch, a local commit alone needs no remote lookup or new PR plan. If the destination is undecided, use the [branch policy](#branch-and-pr-policy) first.
- Confirm the exact paths or hunks and Git actions with the user. Preserve unrelated work, including staged changes. Exclude private notes, `Stage/`, `Context/.local/`, `Context/sources/`, `.tools/`, local model settings, credentials, caches and temporary files.
- Reuse checks for the same candidate and tree. Recheck affected changes when the candidate changes. For shipped changes obtain [FAF confirmation](#4-in-game-verification-user) first. Review the staged diff and make one descriptive commit per approved task. Never commit to `main`.

## 1. Scope

- List the relative paths changed in this task only. Do not mix unrelated work.
- No external runtimes, no game-file changes, no simulation changes (`ui_only = true`).

## Branch and PR policy

- `main` is the only permanent branch and the target for PRs. Do not write to `main` directly or use `dev` for new changes.
- Keep at most one open PR per component. Use branches such as `component/ui/mex-overlays`: `component/<id>/<slug>`, where `<id>` is `core`, `ui`, `hotbuild`, `qol`, `cinema`, `hardcore`, or `shared` (cross-project docs/tooling only) and the slug is lowercase kebab case.
- If an unambiguous open same-repository PR covers the component, append approved commits to its latest head. Create another branch from current `origin/main` only when there is no overlapping open PR. Do not overwrite or reset an existing branch.
- Use `component/integration/<slug>` when components must land together (for example, a changed API or dependency UID). Record the covered components as `Components: core, hotbuild` in the PR body, and resolve any overlap with an open PR before publishing. See the `claret-topic-pr` skill for selection and publication checks.
- Cinema and Hardcore pin the Core UID. When that UID changes, include both dependent manifests in the integration review and check the exact snapshot with all six mirrors present. For an enabled installation, replace Core and its enabled UID-pinned dependants as one compatible set, rather than starting the game in a partially updated state. Compare the literal UID requirements separately from ReUI version minima. This does not require all six mods to update in lockstep or imply that passing the manifest check proves runtime compatibility.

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
- Hotbuild's `CtrlSelectionContract = 1` is a compatibility promise, not a release number: `ContextActions.Execute(action, context, bindingId)` remains hookable for the keyboard fighter/gunship selectors and Runtime marks replaced Move commands. Change the contract only with a coordinated QoL change and tests. QoL accepts historical 105–107 explicitly and otherwise requires this raw exported contract. An older QoL without this acceptance logic may need an update; check the actual active versions and contract instead of inferring compatibility from release age.
- [FAF 3840 manifest guidance](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L39-L73) (source checked 2026-12-16). Confirm the target Vault release and current client rules before upload.

## 3. Local checks

- For each publication candidate, including docs-only changes, run `node Tests/check-docs.cjs --target repo` on the prepared snapshot. Include required skills, helpers and fixtures. A local workspace check alone cannot detect an omitted file in a PR.
- Focused: `node Tests/check-core.cjs --target live --only <pattern>` from the primary checkout. The `live` runner resolves `../mods/` relative to the checkout; do not use it from an unrelated worktree.
- Full: `node Tests/check-core.cjs --target live --quiet` on the working mods, and `node Tests/check-core.cjs --target repo --quiet` on the exact prepared PR snapshot. See [runner setup](testing.md). Both must be green for shipped changes.
- Static checks run first: `#`, `continue`, localization parity, Core↛Hotbuild, version identity.

## 4. In-game verification (user)

- Obtain the user's confirmation of the change in FAF. Record the loaded build, scenario, observed result and limits in [FAF verification by build](faf-checks.md#recording-a-result). An agent can check an authorized disposable session, but cannot provide the user's release approval.
- No sync or commit before this confirmation unless the user explicitly requests an interim snapshot before verification.

## 5. Sync originals → mirrors

From PowerShell at the component branch checkout or linked worktree root:

```powershell
.\Tools\Sync-ClaretMods.ps1 -Mod ClaretUI -Paths @('Main.lua', 'README.md') -WhatIf
```

- List the exact paths and review the **whole-file** diff with each original. Check supported mods in [Sync-ClaretMods.ps1](../Tools/Sync-ClaretMods.ps1). Never route a working-only mod through another component. Preview with `-WhatIf` and perform only approved copies. The script reads originals beside the primary checkout and writes mirrors only in the invoking checkout. It stops on conflicts and checks SHA-256.
- The script validates the component against `-Mod` locally, not against GitHub PRs. For integration pass the approved full list to each invocation, e.g. `-CoveredMods @('ClaretCore', 'ClaretHotbuild')`. This argument is only for integration branches. `shared`, `main`, `dev`, and detached HEAD cannot sync mod mirrors.
- Deletions are not synced: with explicit approval, remove the mirror file with `git rm` in the same commit and mention it.
- Never copy a mirror back over an original.

## 6. Review, commit, and publish

- Follow [local commits](#local-commits). For publication, review the entire PR against current `main` and follow the [live PR and ref checks](../.opencode/skills/claret-topic-pr/SKILL.md#publish-only-on-explicit-approval).
- Publish only the explicitly approved commit/ref to the agreed branch. Never force-push or push directly to `main`. Creating, updating or merging a PR requires explicit approval.

## 7. Close the task

- Update the relevant owner in `Context/` when documented behaviour changes. Report the checked build, results and remaining gaps. After a confirmed Vault publication, if the submitted package is available, compare its relative file paths and raw content hashes with the named Git mirror commit. Include additions and omissions as well as changed bytes; label a scoped comparison as partial and an unavailable package as unverified. Report whether sync is complete, pending or intentionally deferred. A discrepancy is not permission to overwrite originals, sync, commit or push.

## Rollback

- A Git revert requires an approved commit on the component branch. It changes the mirror only. Never copy a mirror over a working mod, even for one file.
- For a working rollback, inspect newer edits and apply only the agreed inverse change to the original. Test and confirm it before any approved original-to-mirror sync. Report remaining differences; do not resync a reverted change back into the release.
