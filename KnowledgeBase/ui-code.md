# UI implementation rules

> **Answers:** scale, depth, lifecycle, input, dialogs, data safety, error handling, snippets. **Read when:** layout shifts, a control leaks, clicks fall through, a dialog hides, a tooltip sticks, scale is applied twice.

Use these MAUI patterns with the target source. Layout tokens, component ownership and key policies belong to your own mod.

## Coordinates and scale

- **Native MAUI:** [`LayoutHelpers.SetWidth` and `SetHeight`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/maui/layouthelpers.lua#L54-L96) scale **numbers** by the pixel factor and floor the result. A lazy value is bound directly. Passing `ScaleNumber(100)` as a number to `SetWidth` at 1.5× produces 225, not 150. Pass the logical 100 once.
- **ReUI only:** check the target `FloorLayouter` and text scaling. A scaled layouter's `Scale` can be a callable `LazyVar`, not a multiplication factor. Do not combine two scaling helpers without checking their input units.
- Save positions in logical units, separately from scale. Recompute constraints on open. Test two scales and a viewport small enough to expose clipping.
- **Projected labels:** [FAF 3841’s start-position marker](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/worldview.lua#L111-L122) passes `(pos.x - Width()/2) / pixelScale` and `(pos.y - Height()/2) / pixelScale` to `AtLeftTopIn(label, worldView, x, y)`. [Its layout helpers](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/layouthelpers.lua#L380-L406) add the parent origin and multiply the offset by scale. Do neither twice. Check a shifted view: origin (100, 45), local pixel point (180, 90), label size (30, 18) pixels, scale 1.5 gives absolute left/top (265, 126). Repeat after resizing or moving the view, not only at origin (0, 0) and scale 1.

## Depth and stacking

- For a parent that can move in the stack, bind depth to it:

```lua
frame.Depth:Set(function() return parent.Depth() + 80 end)
```

- A frozen depth can break when the parent is raised. Pick offsets that respect neighboring controls. The number in the example is illustrative, not a game-wide depth band.
- Keep tooltips above their owner but below unrelated modal overlays. Destroy them with the owner.
- If a control caches another control's depth, update it when the owner moves.

## Controls and lifecycle

- Track controls at creation and destroy them when their feature or owning view is removed.
- Preserve the contract of a shared control while your feature is active, not just after disabling it. Forward unhandled events once with the original receiver and arguments; return the previous handler’s result. For example, [FAF 3841’s `OnHide` contract](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/control.lua#L109-L114) specifies that returning true suppresses child `OnHide` callbacks.
- Even a newly constructed control can inherit a teardown callback. Capture its previous `OnDestroy` before assigning yours and invoke it with the original receiver and arguments; for example, stock [`Edit.OnDestroy`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/edit.lua#L120-L133) and [`Bitmap.OnDestroy`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/bitmap.lua#L91-L100) release class resources. Retire only your owned state; keep cleanup idempotent and safe with an [already-destroyed parent](engine.md#mod-loading-and-ui-lifecycle). Test a prior callback on construction and destroy/recreate.
- When detaching, restore a previous handler only if your wrapper still occupies that slot. If a later wrapper has captured yours, leave its chain intact. While inactive, pass through without retaining disposed controls; repeated toggles must not stack new wrappers.
- If adding work to a shared `OnFrame(self, elapsedTime)`, keep the previous callback running once per delivered frame. Prefer an owned control for animation instead: [a stock fade](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/uiutil.lua#L1203-L1231) stops frame updates on its own bitmap. Do not stop a shared control's frame updates to finish your own animation. Unregister only your subscriptions and clear owned records on completion, cancellation and teardown.
- Remove tooltips using the matching helper before destroying their owner; a tooltip that still references it may fail on hover.
- For replaceable settings pages, keep one live detail subtree. Destroy the outgoing page on switch or collapse and rebuild the incoming page from current settings. Keep any unsaved draft outside the controls. Apply the same pattern to transient warnings that can remain visible after being hidden.
- A `Hide()` call in a mock does not prove that descendants stopped drawing or receiving input. In the actual game, switch pages, collapse and reopen, and check both render and hit-test behavior.

## Hit testing

- Use `DisableHitTest()` on decorative layers such as fills and shadows. Keep it enabled on interactive controls, including a modal blocker that deliberately intercepts input. Test clicks inside and outside the visible panel.
- Hit areas must stay inside the visible window. When a panel shrinks (collapsed section, inline editor), resize the scroll viewport with it: a container taller than the panel keeps its rect, bubbles the press to the panel and swallows clicks in the empty band below the window.
- Do not assume clipping. Child Maui controls can draw outside a smaller parent; verify or clip manually.
- On FAF 3841, [`EnableHitTest()`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/User/CMauiControl.lua#L34-L46) defaults to recursive. Use `EnableHitTest(false)` to re-enable just the surface without re-enabling its decorative children. In [`HandleEvent`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/control.lua#L55-L63), returning `false` passes the event to the parent, not necessarily through to a sibling behind the control.

### Construction input depends on the active provider

- **Stock 3841:** [construction buttons capture `OnClickHandler` during creation](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/construction.lua#L745-L757). [MAUI invokes that handler on eligible release](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/button.lua#L122-L151), but keyboard [`BuildTemplate`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/construction.lua#L2911-L2927) calls it directly. Hooking after the buttons were created can miss their captured handler. Intercepting the shared handler can also affect keyboard input.
- **ReUI.Construction 1.3.0:** [replaces the stock entry points with warning stubs](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI.Construction/Construction.lua#L1643-L1675); its [building-choice tiles enter placement mode on press or double-click](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI.Construction/Modules/Components/BuildOptions.lua#L346-L364). Check which panel actually supplies the controls. Test mouse and keyboard paths separately; do not assume one interception covers both.

## Input and focus

- Ordinary panels should not take game keyboard focus. Text input and explicit capture may take it temporarily; release it on confirm, cancel and teardown.
- For persistent key assignment, use the [FAF key mapper](engine.md#key-mapper) and preserve unrelated actions.
- [FAF 3840 Escape handlers](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/dialogs/eschandler.lua#L39-L70) form a stack: `PopEscapeHandler()` removes the top, not an arbitrary owner. Close nested dialogs inside out. Check that the popup hasn't already handled registration and removal.
- In [MAUI `Edit`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/maui/edit.lua#L156-L166), returning `true` from `OnEscPressed(self, text)` prevents the default text clear. This alone does not establish that focus was released. Check typing, Escape and the next game hotkey separately.
- For FAF 3841, set width before the font, set a character limit and preserve the [default non-text key handler](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/edit.lua#L145-L166). Its [Unicode helper](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UTF.lua#L62-L85) inserts at the caret. Don't append a second copy yourself. The [example edit](examples/ExampleUI/panel.lua) calls `AbandonFocus()` before destruction; the [scenario](scenarios/panel.lua) checks the handler path. Then try real non-ASCII input, close and type in stock chat.
- If a panel is draggable, designate its drag region and verify that dragging and keyboard navigation do not consume unrelated game input.

## Dialogs and drafts

- For an embedded confirmation, keep its overlay and panel above the owner and route Escape to the innermost dialog.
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
- Protect external calls where failure is recoverable. If an optional panel update fails partway through, report the failure and retire or invalidate its stale display; stop only its own refresh work until safe recovery. Keep native callbacks outside the protection of optional work so their original errors and results are preserved. Inject a refresh failure and verify that a neighboring control and its callbacks survive. Measure repeated `pcall` use on hot paths.
- Prefer events or refresh on demand. If periodic updates are needed, bound the work and stop them when there are no consumers.
- Scope caches to the lifetime of the data. Avoid needless allocations in `OnFrame` and key dispatch.
- Stop frame updates when an animation or transition ends.

## Recipes

### Header drag

The [FAF 3840 dragger](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/maui/dragger.lua#L26-L46) reports screen coordinates and already destroys itself on release or cancellation. This example uses a logical `position`, a positive `pixelsPerUnit` for the panel, and your own `ClampPosition` and `PlacePanel`. It owns left-button presses only.

```lua
local previousHandleEvent = header.HandleEvent
header.HandleEvent = function(self, event)
    if event.Type ~= 'ButtonPress' or not (event.Modifiers and event.Modifiers.Left) then
        if previousHandleEvent then return previousHandleEvent(self, event) end
        return false
    end
    local Dragger = import('/lua/maui/dragger.lua').Dragger
    local drag = Dragger()
    local startX, startY = event.MouseX, event.MouseY
    local initialX, initialY = position.x, position.y
    drag.OnMove = function(_, x, y)
        if IsDestroyed(owner) then return end
        position.x = initialX + (x - startX) / pixelsPerUnit
        position.y = initialY + (y - startY) / pixelsPerUnit
        ClampPosition(position)
        PlacePanel(owner, position)
    end
    PostDragger(self:GetRootFrame(), event.KeyCode, drag)
    return true
end
```

At 1.5 pixels per logical unit, 30 pixels of drag should move the stored position by 20 units. Test a right click, drag cancellation and closing the panel mid-drag. Persist only the intended logical position.

## Before calling it done

[Review what changed](testing.md#review-what-changed). A layout stub cannot show which layer received a real click.
