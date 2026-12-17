# Finding a reference implementation

1. Record the reference mod’s name, exact UID and version from its manifest. Prefer the installed code or the matching upstream revision, not the current default branch.
2. Match the behaviour to the smallest entry point, hook or component needed. A similar name or UI does not establish an equivalent contract.
3. Record the author, source link, file, symbol, build and check date. For bytecode or an inaccessible release, record the gap; do not infer missing implementation from unrelated versions.
4. Check the licence for code, assets, fonts and dependencies separately, and keep notices where required. Attribution alone does not grant permission. If reuse rights are unclear, write your own code and assets from documented behavior.
5. Check the active mod roster and any shared hook or global setting before claiming two mods are compatible.

## Strategic icon assets

[FAF Icon Generator](https://github.com/BlackYps/FAF-Icon-Generator) by BlackYps is an optional GIMP authoring reference, not a mod dependency. Its [source](https://github.com/BlackYps/FAF-Icon-Generator/blob/33d1781fb18c57ae797dc092fc1b2e17ddd9048f/icon_generator.py#L82-L115) parses stock `icon_` filenames and distinguishes `rest`, `over`, `selected` and `selectedover`. Compare names with your target game's `/textures/ui/common/game/strategicicons/` assets and preview the variants in game, including hover and selection. Check the tool's [skipped-file report and preview](https://github.com/BlackYps/FAF-Icon-Generator/blob/33d1781fb18c57ae797dc092fc1b2e17ddd9048f/icon_generator.py#L149-L172) if you use it; do not assume every filename was processed. This is the generator's convention, not a complete engine specification. The script [imports `gimpfu`](https://github.com/BlackYps/FAF-Icon-Generator/blob/33d1781fb18c57ae797dc092fc1b2e17ddd9048f/icon_generator.py#L1-L5); compatibility with current GIMP was not verified. Check code and asset reuse rights separately.
