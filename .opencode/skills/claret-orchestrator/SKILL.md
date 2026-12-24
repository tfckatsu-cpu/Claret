---
name: claret-orchestrator
description: Coordinate independent Claret work or arrange a read-only review of a concrete change. Use when delegation has a clear benefit or the user requests independent review.
---

# Coordinating Claret work

Follow the target checkout's [scope and permissions](../../../AGENTS.md#scope-and-permissions). Keep architecture decisions, small changes and ordinary Git tasks in the primary session. Set the working directory per command. Move the session only on explicit request.

## Delegate selectively

Delegate a task when it can produce a useful result independently and briefing the agent costs less than doing it locally. Keep one owner per file. Never delegate exploration of the third-party archive or allow nested delegation.

| Role | Scope |
|---|---|
| **explore** | One isolated read-only lookup worth doing in parallel |
| **claret-recon** | Trace an issue across modules without edits |
| **general** | Implement a well-defined independent change within approved paths |
| **claret-reviewer** | Read-only review of a candidate and its verification evidence |

Use the [configured roles](../../opencode.json). If a role is unavailable, work directly where permitted. Do not silently substitute models. Brief each agent in English with its goal, exact paths, target tree, constraints and relevant evidence. Request a short English report with file and line references, assumptions and gaps. Avoid sharing the entire conversation or raw logs. Review each diff and verify the combined result.

## Independent review

Request review when asked or when a concrete risk warrants a second look, such as a migration that could lose assignments. Give the reviewer the base revision, target (mirror, working original or staged copy), and a diff or file hashes identifying the exact candidate, including intended uncommitted inputs. Name the failure, invariants, a nearby case that must still work, and remaining gaps. Require a verdict with evidence for each blocker, distinguishing checks the reviewer ran on those bytes from evidence they only inspected and what still needs FAF. Recheck affected changes after a fix. If a read-only reviewer is unavailable, disclose the gap.

Reuse verification for unchanged candidates. A dry run ends before any Git write or publication.
