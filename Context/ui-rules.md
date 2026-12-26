# UI implementation rules

Checklist distilled from real Claret bugs. Read together with `ui-style.md` (visual language) and `menu-rules.md` (menu behaviour). When code and this file disagree, the code is the current truth — then fix one of them.

## Coordinates, scale, geometry

- Take sizes from `Theme.Metrics`; do not invent numbers. Current shell: launcher 248 wide, standard panel 1128×1110, compact Core panel 432×368, panel drag header `width-72` × 72, name field 656×36, picker search 300×36, navigation row 40.
- Position everything through `FloorLayouter(scale)`; pass text size as `scale / GetPixelScaleFactor()`.
- An explicitly scaled ReUI layouter exposes `Scale` as a callable `LazyVar`. Use the layouter's sizing methods or `ScaleNumber` for numeric geometry. Claret UI 0.2.50 failed to start the mex panel when it multiplied by `layout.Scale` directly (FAF3840 log, 2026-11-20).
- Apply UI scale exactly once. If a value is already multiplied by the group scale, never multiply it by UI scale again.
- Set a new world marker's position and size before assigning its texture and showing it. Do not query uninitialized MAUI geometry to skip writes; cache the last applied values instead. In FAF 3841 this caused an oversized QoL assist star and a circular `Left`/`Right` evaluation failure.
- For world markers attached to moving units, project `unit:GetInterpolatedPosition()` every UI frame by default. Keep state sampling separate from positioning. QoL's optional assist optimization can reuse projections while the camera is still.
- Keep shared outlines and shell dividers at least one screen pixel thick. `FloorLayouter` rounds a one-unit thickness to zero below scale 1, which can happen at 100% menu scale or when fitting the window on a smaller screen. Compute the far edges from the scaled bounds to keep them aligned.
- Use the shared rounded `Theme.Outline` for Claret UI feature rows, choice buttons, and disclosure and toggle cards, as for the Core launcher.
- Never persist screen coordinates. Store logical values or nothing; recompute on open.
- Verify at 0.75–1.5 UI scale and at 1920×1080 / 2560×1440. A layout that only works at one scale is a bug.

## Depth and stacking

- Always set depth as a live closure: `Depth:Set(function() return frame.Depth()+80 end)`. A frozen number breaks as soon as the panel is raised (menu drag shifts depth by ±1000).
- Bands in use: content 0…+10, overlays +80, dialogs +90…+100, tooltips +60, popups +100. Keep new controls inside their band.
- Tooltips must stay above their owner and below nothing else; destroy them with the owner.
- If a control caches another control's depth, update it when the owner moves.

## Controls and lifecycle

- Core's optional minimap auto-hide changes the window's temporary visibility without changing FAF's `stratview` preference. A manual minimap toggle remains authoritative. The independent border option hides window and minimap decoration controls and restores them when disabled. Both options are off by default and appear under UI → Minimap; their saved values remain in Core. The user confirmed the features and checked manual closing in FAF for Core 0.10.25 / Claret UI 0.2.33 on 2026-11-20. Compatibility with other minimap mods was not specified.

- Create controls inside the feature scope (`scope:Own`) or destroy them explicitly; every `OnDestroy` must chain to the previous handler.
- Core lifecycle destruction is terminal even when requested during startup or cleanup. Registered cleanups run independently in reverse order, and guarded callbacks from closed scopes cannot fail a later run. A scope cannot clean resources that were not registered with it.
- Claret UI starts each component in its own Core lifecycle. Register cleanup as resources are acquired, then bind visibility after `Start` succeeds. A failed start, option change or guarded callback closes that component and reports its ID; sibling overlays keep running. Use `scope:Guard` for event readers that take at most two arguments and need no return value.
- Verify optional HUD elements through repeated on/off toggles in FAF, including every background, fill and icon, not only the option value or a `Hide()` call. In Claret UI 0.2.136 build 20261128-145, the veterancy toggle reached `false` and called `Hide()`, but the user still saw a line above ACU health. Build 20261128-146 destroys the veterancy container and its children on disable and creates fresh controls on re-enable; the user confirmed this worked in FAF on 2026-11-28. The underlying cause of the visible line was not established, so do not assume caching or that every hidden control needs destruction. Mock visibility tests alone did not reproduce the symptom.
- When replacing `OnFrame`, `OnHide`, `OnTextChanged`, `OnClick`, save the previous handler and call it (or restore it) — otherwise menu focus, hover and animations break.
- Remove subscriptions (`OnChanged:Remove`, `Localization.Unsubscribe`) and stop `SetNeedsFrameUpdate(true)` when the control closes or hides.
- Minimap startup acquires subscriptions, visual changes and its ticker transactionally. Cleanup invalidates the run before independently attempting restoration and unbinding. A failed cleanup is retried before another start of that controller; stale callbacks remain inert. Auto-hide restores only the display it hid, including when the minimap display is replaced. A manual toggle cancels any pending visibility restoration. A persistent external cleanup failure is logged and may leave an acquired resource behind.
- `DestroyMouseoverDisplay` / tooltip cleanup on close; a tooltip holding a destroyed control crashes on hover.
- For settings explanations, `Theme.InfoBadge(row, layout, textScale, spec)` and `Theme.HelpBadge(...)` supply the same row-owned hover card with neutral or warning colors. Give them logical `x`, `y`, `popupX`, `popupY`, `popupWidth` (relative to the row) and a `text()` callback returning localized title and body. The optional `popupBottom` raises the card by its actual wrapped height to stay inside the row-relative bottom bound. Call `Refresh()` on language change and `Close()` before hiding an ancestor; use `BeforeParentHide` on a Core inline editor for the scroll-hide path. Destroying the owner also destroys the card.
- Overlays that only dim or catch clicks: `DisableHitTest()` unless they must intercept; otherwise the map loses clicks.
- Hit areas must stay inside the visible window. When a panel shrinks (collapsed section, inline editor), resize the scroll viewport with it: a container taller than the panel keeps its rect, bubbles the press to the panel and swallows clicks in the empty band below the window.
- Do not assume clipping. Child controls can draw outside a smaller parent; verify or clip manually.

## Input and focus

- Panels never take game keyboard focus and never install global key handlers; Hotbuild keys live in the FAF key map.
- Key capture only through `MenuKey`/`IsKeyCaptureActive`; Escape through the FAF escape stack, innermost first.
- Text fields: MAUI `Edit` keeps its native behaviour; do not intercept typing. Verify that game hotkeys do not fire while a field is focused.
- Drag only by the header; the drag offset must survive reopening within a match and must not move other panels.

## Dialogs and drafts

- Confirmation dialogs live inside the owner frame (overlay + panel), use live depths, and add/remove an Escape handler.
- `CanLeave(intent, continuation)` must call `continuation(false)` when the user cancels and must not destroy anything on cancel. A close-cancel that destroys the editor is a known past bug.
- Destructive actions need explicit confirmation; the confirm state resets when its list/dialog closes.
- Preserve unsaved drafts when switching sections; never silently discard.

## Text, localization, states

- Built-in modules use the legacy `ReUI.ClaretCore.Localization.Text`; extensions use the [public localization contract](reference/architecture.md#localization). Keep `en` and `ru` aligned. Never `rawget(_G, 'ReUI')`.
- Game names come from blueprints/`LOC`, not from Claret tables; logs stay English.
- Truncate long UTF-8 labels safely and expose the full text in a tooltip; do not cut bytes.
- State must be readable without colour alone (symbol/text), including toggles and selected rows.
- Status line: `Status(message, true)` for errors; messages are short and actionable.

## Data safety

- Opening a window must not write the profile. Save only deliberate changes through the owning module’s persistence path. Hotbuild uses `Runtime:Commit` / `CommitContext` (candidate + rollback).
- Never delete or rewrite quarantined/invalid records silently; show the problem and let the user act.
- Do not reset other mods' key assignments; own only Claret ids.

## Errors and performance

- Preserve visible update and input-response cadence by default: camera-relative markers, pointer feedback and active animation must follow each relevant UI frame; apply delivered state changes at the next visible update. Optimize expensive discovery and selection separately with indexes, dirty/version invalidation, cached unchanged geometry and bounded admission. Stop work for genuinely hidden/unchanged states, but do not add a timer cap or silently reuse stale projections to reduce cost. A slower visible cadence is an explicit user-enabled, documented last resort only after measuring the same scenario at unchanged cadence; keep normal mode unchanged. Operation counts and host timings do not establish native FPS: use [the matched FAF measurement method](performance-hotspots.md#reproducible-user-check).
- No `error()` inside UI callbacks: a thrown handler leaves half-applied state. Return `false, message` and show it.
- `pcall` only at boundaries (engine calls, profile access). Do not wrap per-frame or per-item work.
- No background polling: react to events; refresh on open, selection change or key press.
- InfoShare has a user-approved, finite exception for template-built work: selecting owned builders arms a 60-game-second watch, with at most 128 watched builders and eight checks per existing sample. It does not alter selection or orders and does no watch checks while game time is stopped. Builders beyond the limit and work started after the watch expires may be missed. This is not a general permission for background polling.
- QoL assist display is a separate exception: while the parent filter, **Show assist**, and at least one role or link display mode are on, sample at most 128 Guard targets per 0.2 seconds (0.3 with **Optimization**) on the existing FAF UI beat. Track unit IDs from sync and read selection without changing it. Do not query assist state in the frame drawing callback. The explicit group selection action rechecks its proposed group before changing selection.
- `AssistMarkers.lua` updates active stars first, then scans at most 48 candidates and admits up to 12 stars per role and view per frame. Each view retains up to 256 spare controls. **Optimization** limits each role to 128 stars per view and reuses projections for up to 1/30 s when stationary. Normal display eventually shows all visible stars. Neither mode limits the Guard group used for selection.
- Mixed engineer assist groups only forwarded build notifications; a newer order invalidates even a single build still in its native handler. Before the first selection restore and its one synchronous retry, require the same temporary helper roster and focus army. Never overwrite another selection while releasing suppression. Report persistent restore failures and release suppression even if FAF failed partway through enabling it (`gamemain.lua:41–44`, FAF 3841, checked 2026-12-12).
- Upgrade arrows use the existing FAF beat only when at least one upgrade category is enabled. Stock structures are not reliably covered by unit sync. Keep guarded discovery and bounded sampling separate from frame drawing. See **Upgrade indicators** in `ClaretUI/README.md` (0.2.139) and the [FAF observations](faf-checks.md#recorded-observations).
- Cache per press, not per frame; avoid allocations in `OnFrame` and in key dispatch.

## LuaPlus dialect

- **Claret bans** `#`, `continue`, `goto` and `//`. Use `table.getn`, `import` and `math.mod`. FAF supports `continue`, but this project does not. Keep functions within the [LuaPlus limits](tech-findings.md#luaplus-dialect-verified-2026-11-18).
- Export module globals with fixed parameters. Neither a chunk return value nor assigning a local to itself exports a public field. Check the [first load error and the actual export](reference/pitfalls.md#faf-and-luaplus); a green static check alone does not establish either.
- Avoid varargs in expression position (`f(x, ...)`, `return ...`). The UI mod bans varargs entirely; see [static coverage by component](testing.md#static-checks-fail-before-any-test-runs).
- MAUI classes such as `Bitmap` and `Group` are callable tables. A function-only type guard rejects them; verify the constructor rather than assuming any table is callable.

## Before you call it done

1. Use `node Tests/check-core.cjs --target live --quiet` for working builds or `--target repo` for the checkout’s release mirrors. See [testing](testing.md).
2. Open/close, section switch, drag, Escape, key capture, language switch, draft cancel/save/delete.
3. At least one real in-game check: rendering, clicks, scale, focus. Stubs and Lua parsing do not prove UI works.
