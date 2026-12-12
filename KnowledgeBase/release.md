# Release and commit

> **Answers:** identifying a build, what to verify before release, and why Claret separates working folders from release mirrors.

## Before release

- Identify the exact artifact to ship. Keep the mod's displayed version, manifest and startup log consistent. A local build identifier helps distinguish changes not yet published.
- For a Vault update, check current FAF rules for the displayed name, integer version, UID, and UID-based dependencies. Keep profile keys and binding IDs stable unless you have an explicit migration plan.
- Record the exact build, configuration, scenario, and observed result. A test against mocks is not proof of load order, rendered UI, input routing, or orders in FAF. See [testing](testing.md).
- Record release notes and rollback information with the published change. Do not mix unrelated edits.

## Claret's working tree and mirrors

Claret tests working mods in the sibling `../mods/` directory. The repository's `mods/` directory holds release mirrors. The team confirms the working build in FAF before copying only the approved paths into the mirrors. The tool checks for conflicts and verifies file hashes; it never copies a mirror back to the original. A green local run does not establish that the Git snapshot has the same contents.

This is a Claret workflow, not an FAF requirement. For Claret commands and approvals, follow `Context/release-checklist.md` in its repository. For other mods, follow the target project's release policy.
