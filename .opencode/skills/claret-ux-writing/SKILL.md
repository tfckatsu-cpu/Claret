---
name: Claret UX Writing
description: Write or review Claret settings labels, switches, tooltips, warnings, UI messages, and feature descriptions in natural Russian and English.
---

# Claret UX Writing

Use for player-facing settings, interface strings, help text, and feature descriptions.

1. Check the relevant implementation and `Context/localization-glossary.md` before describing behavior. If behavior is unclear, verify it or state the uncertainty; do not infer promises from a setting name.
2. Make labels short and specific. A switch label must make its enabled state clear; avoid double negatives where possible. Explain dependencies, exceptions, and consequences in help text when needed to prevent misunderstanding.
3. Describe what happens to the player or their units, not internal implementation. Use familiar FAF terminology and preserve established names. Do not manually translate native unit or order names.
4. Write natural Russian and English independently, then check that both describe the same behavior. Keep the existing localization mechanism and keys intact unless the task explicitly requires changes.
5. Match the available space without sacrificing meaning. Character counts and readability scores are hints, not requirements; check actual layout and scale when relevant.
6. For errors and warnings, describe the verified problem and a useful next step when known. Do not invent causes or recovery actions.
7. Respect the project's UI and menu rules and existing data. Do not change behavior as a side effect of editing copy. Finish with a plain-language pass using the rules above.

Independent project adaptation informed by [content-designer/ux-writing-skill](https://github.com/content-designer/ux-writing-skill), revision 98cacde4ba2dd10ed28df43a8d53eef1e321c539, consulted 2026-12-04.
