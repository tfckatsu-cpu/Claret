# Shipping a FAF UI mod

## Before release

- For an update, the [FAF 3841 manifest notes](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/MODS.LUA#L39-L73) describe keeping the published `name`, increasing the integer `version` and changing `uid`. Compare with the last published release, not a local test build. Confirm the current Vault's requirements before upload.
- Check every [`requires` UID and load-order reference](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/MODS.LUA#L99-L140) to the old identity. With ReUI, a satisfied [component minimum](reui.md#loader) does not repair a stale UID. Source checked 2026-12-16.
- Keep existing profile field names and action IDs unless you deliberately migrate them; test the rollback path as well as an upgrade.
- Install the candidate in a clean test profile with only its required dependencies. Record the actual build and tested artifact identity, load/teardown result, and a focused in-game test for the changed behavior.
- Document install steps, known compatibility limits, credits and licence notices. Do not distribute dependencies or assets merely because they are available in another mod.
