# Dependencies

Claret working tree checked 2026-12-12 (`../mods/Claret*/Main.lua` and `mod_info.lua`). For a release check the selected tree again, including its exact UIDs.

## Claret edges (current)

| Working mod | Direct ReUI requirements in `Main.lua` | Claret dependency |
|---|---|---|
| ClaretCore | Core, Core.Events, UI, Options | No feature mod |
| ClaretHotbuild | Core, UI, Options | Core; optional QoL selection policy |
| ClaretUI | Core, UI, Options | Core |
| ClaretQoL | UI, Options, Units | Core; optional Hotbuild selection service |
| ClaretCinema | UI | Core by version **and** manifest UID |
| ClaretHardcore | Core, UI, Options | Core by version **and** manifest UID |

`Main.lua` declares minimum versions, while `requires` in `mod_info.lua` names exact UIDs. An updated Core UID requires checking both Cinema and Hardcore even when their minimum versions still match. Run `claret-release-dependencies` on the intended tree.

Core never imports feature mods. Hotbuild uses Core's localization, menu, feature registry, key capture, cargo and ring services. For optional integrations see [selection ownership](hotbuild-rules.md#selection-lock-and-qol); for saved data see [profiles](tech-findings.md#profiles-and-key-maps) and [Hotbuild](hotbuild-rules.md#current-data-model).

## Historical third-party survey (2026-11-10)

The diagram, table and hook list below record the reviewed copies at that date, not current installed dependencies. Literal `Context/sources/MainMods/<mod>/...` paths are historical labels: the suffix after the mod folder is mod-relative, and the copied directory is not required for lookup. For current checks inspect the relevant installed `../mods/<mod>/...` or the exact upstream release or revision, when available; identify its version before comparing.

Fact: the table below lists version constraints found in readable code. This is not a complete graph: optional checks, strings in comments, and dependencies inside bytecode need manual review. Arrows in the diagram indicate use, not load order.

```mermaid
flowchart LR
  EconomyMiddle --> Economy[ReUI.Economy]
  Economy --> ReUI
  EUT --> UMT
  Beer --> UMT
  ReUI --> Core[Core: hooks and lifecycle]
  ReUI --> Options[Options: settings]
```

Diagram sources: EconomyMiddle/mod_info.lua (description), ReUI.Economy/Main.lua, EUT/modules/mexmanager.lua, Beer/modules/mexes.lua; ReUI/Core/Core.lua and ReUI/Options/Options.lua from a separate source copy. The diagram is provisional.

| Consumer mod | Constraint found | File |
|---|---|---|
| ACUEnhancements | ReUI.ActionsPanel >= 1.1.0 | Context/sources/MainMods/ACUEnhancements/ACUEnhancements.lua |
| ACUEnhancements | ReUI.LINQ >= 1.4.0 | Context/sources/MainMods/ACUEnhancements/ACUEnhancements.lua |
| ACUEnhancements | ReUI.UI.Views.Grid >= 1.0.0 | Context/sources/MainMods/ACUEnhancements/ACUEnhancements.lua |
| ACUEnhancements | ReUI.Units.Enhancements >= 1.1.0 | Context/sources/MainMods/ACUEnhancements/ACUEnhancements.lua |
| AKA | ReUI.Actions >= 1.3.0 | Context/sources/MainMods/AKA/Main.lua |
| AKA | ReUI.Construction >= 1.2.0 | Context/sources/MainMods/AKA/Main.lua |
| AKA | ReUI.Core >= 1.0.0 | Context/sources/MainMods/AKA/Main.lua |
| AKA | ReUI.Hotbuild >= 1.1.0 | Context/sources/MainMods/AKA/Main.lua |
| AKA | ReUI.LINQ >= 1.1.0 | Context/sources/MainMods/AKA/Main.lua |
| Bi4UI.StrategicRings | ReUI.Options >= 1.0.0 | Context/sources/MainMods/Bi4UI.StrategicRings/Main.lua |
| Ctrl | ReUI.Actions >= 1.2.0 | Context/sources/MainMods/Ctrl/Main.lua |
| Ctrl | ReUI.Core >= 1.0.0 | Context/sources/MainMods/Ctrl/Main.lua |
| Ctrl | ReUI.LINQ >= 1.0.0 | Context/sources/MainMods/Ctrl/Main.lua |
| Ctrl | ReUI.Options >= 1.0.0 | Context/sources/MainMods/Ctrl/Main.lua |
| DelisAcuVetBar | ReUI.Core >= 1.7.0 | ../mods/DelisAcuVetBar/Main.lua |
| DelisAcuVetBar | ReUI.Options >= 2.0.0 | ../mods/DelisAcuVetBar/Main.lua |
| DelisRedundantEcoHelp | ReUI.Core >= 1.7.0 | Context/sources/MainMods/DelisRedundantEcoHelp/Main.lua |
| DelisRedundantEcoHelp | ReUI.Options >= 2.0.0 | Context/sources/MainMods/DelisRedundantEcoHelp/Main.lua |
| DelisTeamPingWheel | ReUI.Core >= 1.7.0 | ../mods/DelisTeamPingWheel/Main.lua |
| DelisTeamPingWheel | ReUI.Options >= 2.0.0 | ../mods/DelisTeamPingWheel/Main.lua |
| DelisUncannyDodgeCommand | none: no ReUI tag, hooks orders.lua itself | ../mods/DelisUncannyDodgeCommand/mod_info.lua |
| DynamicSelectionInfo | ReUI.Core >= 1.1.0 | Context/sources/MainMods/DynamicSelectionInfo/Main.lua |
| DynamicSelectionInfo | ReUI.Options >= 1.0.0 | Context/sources/MainMods/DynamicSelectionInfo/Main.lua |
| GS | ReUI.Actions >= 1.0.0 | Context/sources/MainMods/GS/Main.lua |
| GS | ReUI.Core >= 1.0.0 | Context/sources/MainMods/GS/Main.lua |
| Mouse | ReUI.Options >= 1.0.0 | Context/sources/MainMods/Mouse/Main.lua |
| ReUI | ReUI.Core = 1.0.0 | Context/sources/MainMods/ReUI/ModuleMeta.lua |
| ReUI | ReUI.Core >= 0.0.1 | Context/sources/MainMods/ReUI/ModuleMeta.lua |
| ReUI | ReUI.Core >= 1.2.0 | Context/sources/MainMods/ReUI/UI/QoL/Main.lua |
| ReUI | ReUI.Core >= 1.7.0 | Context/sources/MainMods/ReUI/Main.lua |
| ReUI | ReUI.Functional == 0.2.0 | Context/sources/MainMods/ReUI/ModuleMeta.lua |
| ReUI | ReUI.LINQ >= 1.0.0 | Context/sources/MainMods/ReUI/ModuleMeta.lua |
| ReUI | ReUI.Options >= 1.2.0 | Context/sources/MainMods/ReUI/UI/QoL/Main.lua |
| ReUI | ReUI.UI >= 1.4.0 | Context/sources/MainMods/ReUI/UI/QoL/Main.lua |
| ReUI | ReUI.UI.QoL >= 1.0.0 | Context/sources/MainMods/ReUI/Main.lua |
| ReUI.ActionsPanel | ReUI.ActionsPanel = 1.1.3 | Context/sources/MainMods/ReUI.ActionsPanel/mod_info.lua |
| ReUI.Construction | ReUI.Actions >= 1.3.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.Construction = 1.3.0 | Context/sources/MainMods/ReUI.Construction/mod_info.lua |
| ReUI.Construction | ReUI.Core >= 1.5.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.LINQ >= 1.4.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.Options >= 1.2.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.UI >= 1.4.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.UI.Animation >= 1.1.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.UI.Color >= 1.0.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.UI.Controls >= 1.0.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.UI.Views >= 1.2.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.UI.Views.Grid >= 1.1.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.Units >= 1.0.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction | ReUI.Units.Enhancements >= 1.2.0 | Context/sources/MainMods/ReUI.Construction/Construction.lua |
| ReUI.Construction.Templates | ReUI.Construction.Templates = 1.0.0 | Context/sources/MainMods/ReUI.Construction.Templates/mod_info.lua |
| ReUI.Economy | ReUI.Economy = 1.2.0 | Context/sources/MainMods/ReUI.Economy/mod_info.lua |
| ReUI.Hotbuild | ReUI.Actions >= 1.3.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.Core >= 1.2.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.Hotbuild = 1.1.0 | Context/sources/MainMods/ReUI.Hotbuild/mod_info.lua |
| ReUI.Hotbuild | ReUI.LINQ >= 1.4.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.Options >= 1.0.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.UI >= 1.4.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.UI.Animation >= 1.0.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.UI.Controls >= 1.0.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.UI.Views >= 1.2.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.Hotbuild | ReUI.UI.Views.Grid >= 1.0.0 | Context/sources/MainMods/ReUI.Hotbuild/Hotbuild.lua |
| ReUI.MissilePanel | ReUI.ActionsPanel >= 1.1.0 | Context/sources/MainMods/ReUI.MissilePanel/Main.lua |
| ReUI.MissilePanel | ReUI.Core >= 1.1.0 | Context/sources/MainMods/ReUI.MissilePanel/Main.lua |
| ReUI.MissilePanel | ReUI.MissilePanel = 1.0.0 | Context/sources/MainMods/ReUI.MissilePanel/mod_info.lua |
| ReUI.MissilePanel | ReUI.Options >= 1.0.0 | Context/sources/MainMods/ReUI.MissilePanel/Main.lua |
| ReUI.MissilePanel | ReUI.UI.Views.Grid >= 1.0.0 | Context/sources/MainMods/ReUI.MissilePanel/Main.lua |
| ReUI.Reclaim | ReUI.Core >= 1.3.0 | Context/sources/MainMods/ReUI.Reclaim/Reclaim.lua |
| ReUI.Reclaim | ReUI.Options >= 1.0.0 | Context/sources/MainMods/ReUI.Reclaim/Reclaim.lua |
| ReUI.Reclaim | ReUI.Reclaim = 1.2.1 | Context/sources/MainMods/ReUI.Reclaim/mod_info.lua |
| ReUI.Reclaim | ReUI.UI >= 1.4.0 | Context/sources/MainMods/ReUI.Reclaim/Reclaim.lua |
| ReUI.Reclaim | ReUI.WorldView >= 1.0.0 | Context/sources/MainMods/ReUI.Reclaim/Reclaim.lua |
| ReUI.Score | ReUI.Score = 1.2.4 | Context/sources/MainMods/ReUI.Score/mod_info.lua |
| SplitGroupScatter | ReUI.Actions >= 1.0.0 | Context/sources/MainMods/SplitGroupScatter/Main.lua |
| SplitGroupScatter | ReUI.Core >= 1.0.0 | Context/sources/MainMods/SplitGroupScatter/Main.lua |
| TeamMouse | ReUI.Options >= 2.0.0 | Context/sources/MainMods/TeamMouse/Main.lua |

## `gamemain.lua` Hooks
Confirmed: 14 files found. The number of hooks alone does not prove a conflict.
- `Context/sources/MainMods/ASE/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/Beer/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/Bi4UI.StrategicRings/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/BindStorage/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/BuilderAltSelect/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/cinematics/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/dear-windowing/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/DelisRedundantEcoHelp/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/Mouse/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/Regen Aura Range/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/ReUI/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/Reveal positions/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/TeamMouse/hook/lua/ui/game/gamemain.lua`
- `Context/sources/MainMods/UMT/hook/lua/ui/game/gamemain.lua`
