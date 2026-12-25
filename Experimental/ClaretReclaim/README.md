# Claret Reclaim experiment

## Current draft: optional Claret Core add-on

[Claret Reclaim](ClaretReclaim/README.md) shows a stock mass icon at each selected delivered reclaimable object. The installable folder is `ClaretReclaim/`; it plugs into **F10 → Claret**, not ClaretUI or the stock Interface options. Requires the matching Claret Core and its ReUI framework; **ReUI.Reclaim is a separate, optional comparison mod, not a dependency**. See [verification](VERIFICATION.md) for source tests, measured limits and the remaining native check. No shipped Claret mirror is modified.

The `606a970` draft was the standalone import. Its old install ZIP, file layout, native options page and benchmarks are not the current add-on. Do not copy the historical integration patch or old folder over a running installation.

## Original grid prototype (archive)

Archived from Claret UI 0.2.112, build 20261121-115, on 2026-11-21. This folder is outside the game's mod directory.

`ClaretUI/` preserves the renderer, spatial index, data feed, and FAF reclaim hook with their original module paths. `integration.patch` records the options, RU/EN settings, and runtime registration relative to the Claret UI mod root. Review that patch against the current mod before restoring the feature. `claret-ui-reclaim.lua` is its standalone local regression test and expects the project root as the working directory.

The experiment shows individual mass labels at close zoom and cell sums at far zoom. The settings include a minimum mass per prop and label scale. The vanilla toggle and Ctrl+Shift activate the display when Claret owns the overlay. The installed ReUI.Reclaim 1.2.1 and FAF 3841 served as behaviour references. The build 115 log recorded 128 displayed overview labels at a threshold of 10. Live visibility and FPS were awaiting user confirmation when the experiment was archived.
