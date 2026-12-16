# UI implementation rules

> **Answers:** scale, depth, lifecycle, input, dialogs, data safety, error handling, snippets. **Read when:** layout shifts, a control leaks, clicks fall through, a dialog hides, a tooltip sticks, scale is applied twice.

Use these MAUI patterns with the target source. Layout tokens, component ownership and key policies belong to your own mod.

## Coordinates and scale

- Use named logical sizes owned by your mod. Scale them once.
- Native MAUI uses its own layout helpers; with ReUI, verify the target version’s `FloorLayouter` and text scaling before using them.
- With ReUI, a scaled layouter exposes `Scale` as a callable `LazyVar`. Use its sizing methods or the verified `ScaleNumber` helper rather than multiplying by `layout.Scale`.
- Apply UI scale exactly once. If a value is already multiplied by the group scale, never multiply by UI scale again.
- Never persist screen coordinates. Store logical values or nothing; recompute on open.
- Verify at two meaningfully different scales and resolutions; include a small viewport or large scale that stresses clipping.
- If saving position and scale, store them separately in logical units and recompute the rendering constraints on open.

## Depth and stacking

- Always set depth as a live closure, never a frozen number:

```lua
frame.Depth:Set(function() return parent.Depth() + 80 end)
```

- A frozen depth can break when the parent is raised. Pick offsets that respect neighboring controls. The number in the example is illustrative, not a game-wide depth band.
- Tooltips stay above their owner and above nothing else; destroy them with the owner.
- If a control caches another control's depth, update it when the owner moves.

## Controls and lifecycle

- Track controls at creation and destroy them when their feature or owning view is removed.
- Every `OnDestroy` chains to the previous handler:

```lua
local previousDestroy = control.OnDestroy
control.OnDestroy = function(self)
    cleanup()
    if previousDestroy then previousDestroy(self) end
end
```

- Replacing `OnFrame`, `OnHide`, `OnTextChanged`, `OnClick` follows the same rule: save and call the previous handler, or restore it. Otherwise menu focus, hover and animations break.
- Unregister subscriptions using the matching API. Disable frame updates (for example with `SetNeedsFrameUpdate(false)` when that control exposes it) or detach the update handler when no active work remains.
- Remove tooltips using the matching helper before destroying their owner; a tooltip that still references it may fail on hover.
- For replaceable settings pages, keep one live detail subtree. Destroy the outgoing page on switch or collapse and rebuild the incoming page from current settings. Keep any unsaved draft outside the controls. Apply the same pattern to transient warnings that can remain visible after being hidden.
- A `Hide()` call in a mock does not prove that descendants stopped drawing or receiving input. In the actual game, switch pages, collapse and reopen, and check both render and hit-test behavior.
## Hit testing

- Disable hit testing on decorative layers such as fills and shadows. Keep it enabled on interactive controls, including a modal blocker that deliberately intercepts input. Test clicks inside and outside the visible panel.
- Hit areas must stay inside the visible window. When a panel shrinks (collapsed section, inline editor), resize the scroll viewport with it: a container taller than the panel keeps its rect, bubbles the press to the panel and swallows clicks in the empty band below the window.
- Do not assume clipping. Child Maui controls can draw outside a smaller parent; verify or clip manually.
- Decorative controls (panel fills, shadows, masks) always `DisableHitTest()`.

## Input and focus

- Ordinary panels should not take game keyboard focus. Text input and explicit capture may take it temporarily; release it on confirm, cancel and teardown.
- For persistent key assignment, use the [FAF key mapper](engine.md#key-mapper) and preserve unrelated actions.
- Use the target game’s Escape behavior, closing the innermost active dialog first. Verify whether another mod already owns the relevant hook.
- Text fields keep native MAUI `Edit` behaviour; do not intercept typing. Verify that game hotkeys do not fire while a field is focused.
- If a panel is draggable, designate its drag region and verify that dragging and keyboard navigation do not consume unrelated game input.

## Dialogs and drafts

- Confirmation dialogs live **inside** the owner frame (overlay + panel), use live depths, and add/remove an Escape handler.
- Cancel must leave the dialog or draft in the expected state. Never destroy the editor or mutate saved data as a side effect of declining a close.
- Destructive actions need explicit confirmation; the confirm state resets when its list or dialog closes.
- Preserve unsaved drafts when switching sections; never silently discard.

## Text and states

- Give your mod its own localization keys and a fallback. Check long translated labels at the target scale and resolution.
- Read stock game names from blueprints and `LOC` rather than duplicating game strings.
- Truncate long UTF-8 labels safely and expose the full text in a tooltip; never cut bytes.
- State must be readable without colour alone (symbol or text), including toggles and selected rows.
- Show short, actionable errors next to the affected control. Do not signal success until the save succeeds.

## Data safety

- Opening a window must not write the profile.
- Validate and save deliberate changes through the project’s existing options or profile API. Handle a failed write without silently losing the previous state.
- Never delete or rewrite quarantined or invalid records silently: show the problem and let the user act.
- Do not reset other mods’ assignments. Update only IDs owned by your mod.

## Errors and performance

- A thrown callback can interrupt cleanup or leave a change half-applied. Handle expected failures at the boundary, and report them through the owning interface.
- `pcall` only at boundaries (engine calls, profile access). Never per frame, per item or per dispatch loop iteration.
- Prefer events or refresh on demand. If periodic updates are needed, bound the work and stop them when there are no consumers.
- Cache per press, not per frame; avoid allocations in `OnFrame` and key dispatch.
- Stop frame updates when an animation or transition ends.

## Recipes

### Header drag

Illustrative MAUI drag wiring. This uses the native dragger, not an independent polling loop. Supply the panel position, `ClampPosition`, and `PlacePanel` for your own layout. Verify how the previous handler should be chained in your control.

```lua
header.HandleEvent = function(self, event)
    if event.Type ~= 'ButtonPress' or (event.Modifiers and event.Modifiers.Right) then return end
    local Dragger = import('/lua/maui/dragger.lua').Dragger
    local drag = Dragger()
    local startX, startY = event.MouseX, event.MouseY
    local initialX, initialY = position.x, position.y
    drag.OnMove = function(_, x, y)
        position.x, position.y = initialX + x - startX, initialY + y - startY
        ClampPosition(position)
        PlacePanel(owner, position)
    end
    drag.OnRelease = function(self) self:Destroy() end
    drag.OnCancel = function(self) self:Destroy() end
    PostDragger(self:GetRootFrame(), event.KeyCode, drag)
    return true
end
```

Clamp to visible bounds and keep each panel’s offset separate. If the mod saves positions, persist logical coordinates only on an explicit change.

## Before calling it done

Use [in-game checks](testing.md#in-game-checks). Exercise the behavior you changed: clicks inside and outside, closing/reopening, focus release, or scale changes as applicable. A layout stub cannot show which layer receives real input.
