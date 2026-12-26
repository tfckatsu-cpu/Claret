---
name: claret-project
description: Diagnose a Claret issue in FAF, check build-specific Lua or ReUI behaviour, or verify a change in a disposable game session.
---

# Claret in FAF

## Identify what ran

- Match the loaded module’s own version/build log (including `BuildStamp` where the module reports it) to the intended original's `Main.lua` and `mod_info.lua`. A prepared mirror alone cannot identify the installed build.
- For engine questions, read `lua/version.lua` and the relevant hook in the installed game archive read-only. Windows installations may use `C:/ProgramData/FAForever/gamedata/lua.nx2`. The filename survives updates, so record the patch and commit.
- For ReUI questions, inspect the installed manifest and component, or the exact upstream revision. Treat [dated comparisons](../../../Context/reui-notes.md) as leads. State any unresolved API assumptions.

## Verify one scenario

1. Reuse relevant results or run a [focused test](../../../Context/testing.md#find-the-first-regression-test) on the matching tree. Use synthetic profiles. The local runner exercises Lua logic with mocked UI and cannot confirm rendering, input routing or engine orders.
2. With computer access and an authorized disposable test session, follow the current computer-use rules and check the requested scenario. Protect unsaved work and other matches. Never edit real preferences, game files or launch wrappers. If the scenario is unavailable, explain what remains unverified.
3. For a [CLI-staged session](../../../KnowledgeBase/first-check.md#check-then-run), refresh the candidate and run again; F10 does not restage copies. Compare the new run ID and staged mod hashes. Use **Menu (F10) → Restart game** only in an authorized disposable session loading the edited files directly. Verify the loaded build and UI scale.
4. On failure, use `node .tools/faf-log.cjs` if available, or read only relevant lines from the end of the current log. Separate observations, local results and remaining uncertainty in the [verification record](../../../Context/faf-checks.md#recording-a-result).

An agent's observation does not authorize a release. Follow the [maintainer confirmation rule](../../../Context/release-checklist.md#4-in-game-verification-user) before syncing or committing shipped changes.
