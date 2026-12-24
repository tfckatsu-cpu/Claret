# Dependencies

This table describes **repository mirrors**. For [working originals](README.md#pick-the-target-first) read each target `Main.lua` and `mod_info.lua` instead. Source check for the other rows: 2026-12-24, `66d2939193775ab60752a9b5a57b85b51b51fda7` (the `Main.lua` and `mod_info.lua` files). The ClaretUI row reflects its current mirror. The [November survey](archive/third-party-dependencies.md) covers third-party copies only.

## Claret edges (current)

| Mod | Declared ReUI components | Minimum ClaretCore | Pins Core UID |
|---|---|---|---|
| ClaretCore | Core, Core.Events, UI, Options | — | — |
| ClaretHotbuild | Core, UI, Options | 0.10.45 | No |
| ClaretUI | Core, UI, Options | 0.10.45 | No |
| ClaretQoL | UI, Options, Units | 0.10.41 | No |
| ClaretCinema | UI | 0.10.46 | Yes |
| ClaretHardcore | Core, UI, Options | 0.10.43 | Yes |

This is not a list of all runtime calls: Cinema declares ReUI.UI and calls ReUI.Core through the Claret Core requirement. Minimum component versions in this set: `ReUI.Core` 1.7.0, `ReUI.Options` 1.2.0, `ReUI.Core.Events`, `ReUI.UI` and `ReUI.Units` 1.0.0 each. These are component versions, not the ReUI package version.

- A **Core version** change affects `ReUI.Require` in feature `Main.lua` files. Check each declared minimum against the provider, not the integer Vault version.
- A **Core UID** change affects exact `requires` entries in Cinema and Hardcore `mod_info.lua` even if the versions still satisfy the minimums. Check [Vault identity](release-checklist.md#faf-mod-vault-updates) separately; do not infer a new UID from a local build stamp.
- Run [`claret-release-dependencies.lua`](testing.md#find-the-first-regression-test) on the intended tree. The [docs gate](testing.md#documentation-checks) also compares the minimum and UID pin columns to the release mirrors.

Core never imports feature mods. Hotbuild uses Core's localization, menu, feature registry, key capture, cargo and ring services. For optional integrations see [selection ownership](hotbuild-rules.md#selection-lock-and-qol); for saved data see [profiles](tech-findings.md#profiles-and-key-maps) and [Hotbuild](hotbuild-rules.md#current-data-model).

## Optional features and conflicts

Check the **active roster for the session**, not the installed folders. Passing the loader checks above does not guarantee that a particular input handler was installed. The rules below come from QoL `Main.lua`, `modules/SmartSelectionPolicy.lua` and `modules/SelectionBox.lua` (`20261213-11`) and Hotbuild `Main.lua`, `modules/SelectionLock.lua` and `modules/ContextActions.lua` (`20261213-1`), checked 2026-12-13. They describe Claret's decisions, not a compatibility test of a third-party build.

| Situation | What Claret does | Where to verify |
|---|---|---|
| QoL active without Hotbuild | QoL can own Ctrl-Move without a Hotbuild keyboard hook. Hotbuild alone does not provide Ctrl-Move. | `Tests/claret-qol-ownership.lua` |
| Standalone Ctrl (`ctrl-v02` or name `Ctrl`) | QoL skips `claretqol.ctrl_lock`. The Instant Assist check is independent. | QoL `ctrlReason`; `Tests/claret-qol-ownership.lua` |
| Standalone Instant Assist (name `Instant Assist`, UID `instant-assist-1.1.1` or `instant-assist-v01`) | QoL skips `claretqol.instant_assist`. This does not disable assist stars. | QoL `available` and `reason`; `Tests/claret-qol-base.lua` |
| Replay or missing roster table | QoL does not install either handler. Replays also lack the selection filter and builder exports. | `Tests/claret-qol-base.lua`, `Tests/claret-qol-ownership.lua` |
| Malformed roster entry, not exactly one recognized QoL, or multiple Hotbuild copies | QoL declines Ctrl ownership before probing Hotbuild. This stricter check is specific to Ctrl. | `Tests/claret-qol-ownership.lua` |
| One Hotbuild detected | QoL accepts canonical Hotbuild UIDs 105–107 directly. Other canonical IDs require raw `CtrlSelectionContract = 1` and a raw `Execute` function in `ContextActions.lua`. A bad name/UID pair or a failed probe blocks Ctrl. | [Release contract](release-checklist.md#faf-mod-vault-updates) · `Tests/claret-qol-ownership.lua` |
| Delis UID `delis-better-selection-control-v6` | Hotbuild stops lock setup before checking QoL. This check is for that exact UID, not every mod with a similar name. | `SelectionLock.DelisActive`; `Tests/hotbuild-selection-lock.lua` |
| QoL absent or `SelectionLockFilterV1` missing | Hotbuild leaves lock assignments intact but cannot activate the lock. `BuilderSelectionV1` alone is insufficient. | [Selection lock and QoL](hotbuild-rules.md#selection-lock-and-qol) · [provider warnings](reference/pitfalls.md#claret-messages) |
| Selection host inactive or no `AttachBox` | Domain gestures are inactive; wheel input stays with the game. Engineer and factory shortcuts require the host but not the gesture extension. | `Tests/hotbuild-selection-lock.lua` |

For a missing Ctrl or Instant Assist handler, first check whether the feature was registered at all. In a live registry `nil, message` differs from `disabled` ([state lookup](reference/architecture.md#diagnose-a-missing-feature)). For Hotbuild lock, also check `isReplay == false`, an active service, a positive focus army and the `IsIgnoredSelection` function. `Selection handoff active` confirms the handoff was committed; the generic Hotbuild `ready` line does not.
