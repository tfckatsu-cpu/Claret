# Shipping a FAF UI mod

## Before release

- Compare the manifest name, UID, integer release version and dependency IDs against the candidate being shipped. When using ReUI, check the module and component versions separately.
- Keep existing profile field names and action IDs unless you deliberately migrate them; test the rollback path as well as an upgrade.
- Follow the target Vault’s version and update rules. Check each release identity against those rules and avoid copying placeholders from a sample manifest.
- Install the candidate in a clean test profile with only its required dependencies. Record the actual build and tested artifact identity, load/teardown result, and a focused in-game test for the changed behavior.
- Document install steps, known compatibility limits, credits and licence notices. Do not distribute dependencies or assets merely because they are available in another mod.
