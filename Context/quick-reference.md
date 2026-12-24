# Claret: product overview

Start from the [maintainer map](README.md) for engineering rules. Read the selected tree's `Main.lua`, `mod_info.lua` and README for its version, UID and actual features. Working builds can be ahead of release mirrors.

| Component | Responsibility |
|---|---|
| Core | Shared lifecycle, public API, menu, theme, localization, diagnostics and selection feed. No feature dependency. |
| Hotbuild | Building presets, templates, keyboard pairs and multifunction actions. Always active. |
| UI | Game overlays, including Selection Info (**Информация выделения**), indicators, notifications and InfoShare. |
| QoL | Assist, selection policies, Ctrl-Move, startup and frame settings. |
| Cinema | Camera routes, recording controls and a separate shortcut layout. |
| Hardcore | Local challenge settings and build limits. Check for the mirror in the selected snapshot. |

Use **F10 → Claret** for [settings](menu-rules.md). Registration and sizing belong to Core. For display values use the target Core's `modules/Theme.lua` and [visual rules](ui-style.md).

For cross-mod work check [dependencies](dependency-map.md#claret-edges-current), [Hotbuild data ownership](hotbuild-rules.md#current-data-model) and [selection policies](hotbuild-rules.md#selection-lock-and-qol). For pending verification see [known limitations](known-limitations.md) and [next checks](faf-checks.md#next-checks).
