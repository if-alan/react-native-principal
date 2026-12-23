---
ownership: agent-owned
last-updated: {{DATE}}
updated-by: /rn-implement, /rn-docs
---

# Memories

> Durable facts and intentional choices that triage must remember across sessions.
> This file lives at `{docs_dir}/MEMORIES.md` (app) or `{docs_dir}/units/<unit>/MEMORIES.md` or `{docs_dir}/flows/<slug>/MEMORIES.md`.
> `{docs_dir}` is the worktree for the current project branch, outside the app repo.
> `/rn-implement` reads the app file, then unit files that apply to the blast radius.
> Ids (`M-NNN`) are a sequence in this file on this branch. `/rn-docs --merge` renumbers a collision with the other branch.
> `confirmed` entries are ground truth — never re-flag them as issues.
> `inferred` entries are agent proposals — `/rn-docs` or `/rn-implement` must get your approval before acting on them.
>
> Created lazily — do not author an empty copy. `/rn-docs` and `/rn-implement` create this file on the first confirmed or inferred entry.
> Cap: ~200 characters per `memory` cell. Longer context belongs in PRODUCT.md, STRUCTURE.md, TECH.md, or the unit FEATURE.md.

## Memory table

| ID | Date | Scope | Type | Status | Memory | Evidence |
|----|------|-------|------|--------|--------|----------|
| — | — | — | — | — | — | — |

## Type guide

| Type | When to use |
|------|------------|
| `deliberate-deviation` | Intentional departure from `{docs_dir}/TECH.md` or `react-native-standards` |
| `business-rule` | A constraint imposed by the business that looks wrong but is correct |
| `constraint` | A technical or legal limitation that restricts normal patterns |
| `preference` | A team preference that differs from the general standard |
| `gotcha` | A known trap in this codebase that future agents should not fall into |

## Status guide

| Status | Meaning |
|--------|---------|
| `confirmed` | You approved this memory; triage treats it as ground truth |
| `inferred` | Agent proposal; not yet confirmed; triage surfaces it but does not skip the finding |
