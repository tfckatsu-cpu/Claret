# Claret menu: launcher, sections, keybind

> Claret-specific reference. Verify version-sensitive details in the selected tree and follow the current maintainer owner page.

> **Answers:** launcher/panel geometry, section registration, key capture, Escape, drag, welcome window. **Read when:** the menu will not open or close, a section is missing, a draft is lost, input is captured wrongly. **Next:** `architecture.md` for the contract; [UI rules](../ui-rules.md) for depth and input.

All Claret settings live in **F10 → Claret**. There are no ReUI Options tabs for Claret UI. `ClaretCore/hook/lua/ui/game/tabs.lua` places Claret first in the stock F10 menu so it stays visible in short windows. `ClaretCore/modules/Menu.lua` owns the settings panels and `modules/MenuKey.lua` owns the shortcut.

## Shell

- Two panels: a compact **launcher** (248 wide, up to 400 high) and a **settings panel** to its right (`panelWidth` 1128, `panelHeight` 1110) separated by `panelGap` 16.
- First open in a match shows the launcher. Selecting a section opens settings. Reopening in the same match restores the open section or the launcher.
- Settings close button returns to the launcher; launcher close button closes everything.
- Before closing or switching sections Core calls `CanLeave` on the active section; the editor survives a cancel.
- The whole group is scaled to fit the screen and the UI scale; scale is applied once. On small screens the group shrinks — check readability.
- Panels are dragged independently by their headers and keep positions **within the match** when reopened. Positions are not written to the profile.
- Raising a panel shifts its depth by ±1000, so every overlay, dialog and tooltip uses a live depth closure ([UI rules](../ui-rules.md)).
- Opening motion: 160 ms position shift, launcher fades in, group fades out on full close. Frame updates stop when the transition ends. Do not animate opacity of nested controls during normal use (it would overwrite per-control alpha states).

## Sections

Use the [v1 registration example](architecture.md#settings-section-contract) for a new extension. Core 0.10.44 refreshes the launcher when a module registers, even while the menu is open. It shows up to six rows before scrolling. Leave order to Core.

`inline(parent, layout)` builds the page and must return an editor. Core invokes its optional callbacks in **two different ways** (`ClaretCore/modules/Menu.lua`, checked 2026-12-12):

| Call as made by Core | Contract |
|---|---|
| `editor.CanLeave(intent, continuation)` | No `self`. The intent is `'close'` or `'section'`. Return `true` to leave now. For a dialog return `nil`, then call `continuation(true)` to proceed or `continuation(false)` to keep the draft. |
| `editor.OnLanguageChanged()` | No `self`. Capture the controls in a closure and refresh translated text. |
| `editor:AfterParentShow()` | Receives `self`. The page can become visible more than once. Build remembered content once, then refresh it. |
| `editor:OnResize(innerWidth, innerHeight)` | Receives `self` and the content dimensions after insets. Do not subtract the insets again. |

Using `function editor:CanLeave(...)` shifts the arguments: the intent becomes `self` and the continuation moves into the intent slot. If a click stops closing a page, check the signature before changing the Escape handler.

- Use `layout.scale` once. For an inline page, `layout.setSize(w, h)` adds 48 horizontally and 124 vertically. For one dimension use `layout.setWidth(w)` or `layout.setHeight(h)`.
- Master-detail pages need **named** fields: `layout.setSize(w, h, {split = x, left = leftHeight, right = rightHeight})`. A positional array leaves `columns.split` nil. The empty part of the bounding rectangle passes pointer input through.
- Build remembered pages in `AfterParentShow`, not inside `inline(...)`; building while the panel is hidden leaves size-only Maui controls with a circular `Left`/`Top` chain (game-log error).
- The unused "accessory" hook is not used; do not resurrect it.

## Keybind

- Stable action id `ClaretCore_OpenMenu`, category `Claret`, shown in F1.
- Default **Ctrl+Alt+C**, assigned once and only if free. If occupied, no automatic assignment.
- The keymapper stores the binding in the [standard FAF key profile](../../KnowledgeBase/engine.md#profiles-and-preferences); there is no second `OptionValue` copy.
- Change: F10 → Claret → Core → **Change**, then press a combination; saved immediately. Escape cancels. **Clear binding** removes the assignment; the F10 entry stays available, and the default is not re-assigned in a later match.
- Conflicts are rejected with the owner's name. Keep the saved normal and debug maps separate: the effective lookup merges them. A session-only shortcut is not a saved assignment, and remapping or clearing removes only this action's entries from their own layer. An unreadable key profile is not rewritten. Existing foreign owners and generated modifiers are not touched by the menu's engine updates.
- Pressing the binding while the menu is open does not create a second window and does not discard the Hotbuild draft.

## Input

- Panels never take game keyboard focus; game hotkeys stay available.
- Menus do not handle Tab/Shift+Tab or Enter/Space navigation.
- Escape goes through the FAF escape stack: innermost dialog and active key capture first, then the menu.
- Key capture is temporary: takes input on start, releases on save, cancel or teardown; stops when the menu closes or changes sections.
- Text fields take focus only while focused; `Edit` keeps native behaviour.
- Claret Hotbuild reads physical Ctrl/Shift/Alt while its page is visible, including with the pointer over the map, without focus and without consuming game input. On-screen modifier controls remain available.
- Do not dim the map and do not intercept mouse input outside the panels. The transparent area of the welcome window is the one exception: it closes the window on `ButtonPress` and passes the event to the parent.

## Welcome window

- Appears at game start until the user enables "Do not show again"; the checkbox can be toggled before closing. Stored as a Core ReUI option.
- Restorable from F10 → Claret (row "Hide welcome on startup").
- No keyboard focus, no map dim, Escape via FAF stack.
- The Nunito setup section is always shown, even when both fonts are installed; clearing `Game.prefs` is described as a recommendation, including which settings it resets.

## Closing

- Closing removes subscriptions, Escape handlers and temporary key capture.
- `CanLeave` protects drafts on both close and section switch; `continuation(false)` cancels without destroying the editor.
- A separate window opened through `actions[].open(parent)` returns a window with `RequestClose()` and `OnDestroy`, owned by the passed parent; restore focus on close.
