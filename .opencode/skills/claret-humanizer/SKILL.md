---
name: Claret Humanizer
description: Edit Claret prose and player-facing text for natural, direct Russian or English while preserving meaning, facts, and the writer's voice.
---

# Claret Humanizer

Use when writing or editing Claret descriptions, documentation, interface text, or substantial user-facing prose. Adapt the language and tone to the audience and the user's request.

- Say the actual thing directly. Remove empty introductions, repetition, inflated claims, promotional language, and formulaic contrasts.
- Prefer natural phrasing over mechanical bans on punctuation, words, or sentence patterns. Russian punctuation should remain idiomatic.
- Preserve factual claims, uncertainty, technical terms, names, numbers, and the intended behavior. Never invent details to make a text sound more specific.
- Do not change code, commands, identifiers, links, or translations merely to improve prose.
- For UI strings, also load `claret-ux-writing`; follow `Context/localization-glossary.md` and the relevant feature's actual behavior.
- Return the requested result, not a mandatory before/after analysis.

Independent project adaptation informed by [blader/humanizer](https://github.com/blader/humanizer), version 4.0.0, revision a32f24407364c74c812b43c15926d638bee1e072, consulted 2026-12-04.
