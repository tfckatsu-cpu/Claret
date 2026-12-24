# Hardcore defense restrictions and quotas (inactive)

The PD/T1 AA restriction and the PD quota are intentionally disabled in the release mirrors (Hardcore 0.1.20, source checked 2026-12-24 at `f6e709f4e450ad969374e66cd4b95f3696a16bea`). This is historical/experimental reference, not an enabled mod or an instruction to restore the switches. The saved preferences and counter position remain intact. Check the actual working original separately.

The preserved implementation in `ClaretHardcore/modules/DefenseQuota.lua` counts observed completions against a limit of two per T1/T2 point-defense tier. `modules/Construction.lua` retains defense exclusion and quota guards for individual and template placement. These helpers are not active capabilities: `modules/Session.lua` currently recognizes only the `anonymous`, `construction` and `screamer` challenge keys; their saved values and session eligibility still govern activation.

`Tests/claret-hardcore.lua` checks both the inactive state (saved `defense` and `defenseQuota` preferences are preserved but cannot be toggled) and isolated historical helper behavior. Passing the latter does not mean Hardcore enforces the quota in a match. Keep the tests as protection for the retained code; do not reactivate the feature or migrate/delete preferences to make a test pass.
