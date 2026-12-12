---
name: claret-project
description: Verify Claret in FAF, check installed Lua/ReUI versions, and distinguish in-game evidence from local tests.
---

# Claret / FAF

Follow the project's [scope and delegation rules](../../AGENTS.md). Use the [maintainer map](../../Context/README.md) to select the relevant section once.

## Identify the build

- Check `Main.lua`, `mod_info.lua` and the startup stamp in the tree actually loaded. Do not assume a prepared release is installed.
- Read `lua/version.lua` inside `C:/ProgramData/FAForever/gamedata/lua.nx2` read-only. Verify the patch and commit; updates reuse the same filename. Match the exact symbol or hook in that build.
- Check the installed ReUI manifest and component file before relying on [dated source comparisons](../../Context/reui-notes.md). Use an exact upstream revision when local sources are unavailable. Mark unresolved API claims explicitly.
- Run the relevant [local tests](../../Context/testing.md) first. Check profile changes with synthetic records; never test against real user data.

## In-game checks

The user allows using the computer for Claret checks. When a control tool is available and an in-game check helps the task, inspect the game state and reproduce the problem or verify the change yourself instead of offloading it to the user. Follow the current computer-use instructions; do not disturb someone else's or an important match and do not lose unsaved data. If the game is unavailable or a check is impossible, state the exact limitation.

To reload changes quickly in a suitable test match: reveal the hidden top panel, press the first button "Menu (F10)", then "Restart game" and wait for the new match. The user explicitly allowed this for testing; check the current state and never restart an important or networked game without separate permission. Mind the UI scale and the active mod version. After a check, distinguish what you actually saw, local test results and unverified scenarios; on failure read the current game log.
