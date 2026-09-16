---
ownership: agent-owned
last-updated: {{DATE}}
updated-by: /rn-triage, /rn-docs
---

# Memories

> Durable project facts and intentional choices that triage must remember across sessions.
> `/rn-triage` reads this file before classifying any finding.
> `confirmed` entries are ground truth — never re-flag them as issues.
> `inferred` entries are agent proposals — `/rn-docs` or `/rn-triage` must get your approval before acting on them.
>
> Created lazily — do not author an empty copy. `/rn-docs` and `/rn-triage` create this file on the first confirmed or inferred entry.
> Cap: ~200 characters per `memory` cell. Longer context belongs in PRODUCT.md, STRUCTURE.md, or TECH.md.

## Memory table

| ID | Date | Scope | Type | Status | Memory | Evidence |
|----|------|-------|------|--------|--------|----------|
| — | — | — | — | — | — | — |

## Type guide

| Type | When to use |
|------|------------|
| `deliberate-deviation` | Intentional departure from `docs/TECH.md` or `react-native-standards` |
| `business-rule` | A constraint imposed by the business that looks wrong but is correct |
| `constraint` | A technical or legal limitation that restricts normal patterns |
| `preference` | A team preference that differs from the general standard |
| `gotcha` | A known trap in this codebase that future agents should not fall into |

## Status guide

| Status | Meaning |
|--------|---------|
| `confirmed` | You approved this memory; triage treats it as ground truth |
| `inferred` | Agent proposal; not yet confirmed; triage surfaces it but does not skip the finding |
