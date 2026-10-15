---
ownership: agent-owned
last-updated: {{DATE}}
updated-by: /rn-triage, /rn-docs
---

# Tech Debt

> Created lazily — do not author an empty copy. `/rn-triage` creates this file on the first DEFERRED item; `/rn-docs` writes it only when brownfield analysis finds gaps.
> This file lives at `{docs_dir}/TECH_DEBT.md` for the current project branch. There is one ledger per branch, not per unit.
> Ids (`TD-NNNN`) are a sequence in this file on this branch. `/rn-docs --merge` gives a colliding source-branch row the next free id.
> Entries are added automatically. Do not remove entries manually — resolve them via a ticket and mark `status: resolved`.

## Active entries

| ID | Date | File | Issue | Standard | Priority | Status | Ticket |
|----|------|------|-------|----------|----------|--------|--------|
| TD-0001 | {{DATE}} | {{FILE:LINE}} | {{ISSUE}} | {{STANDARD}} | {{high\|medium\|low}} | open | — |

## Priority guide

| Priority | Meaning |
|----------|---------|
| high | Frozen/deprecated API — time bomb; must fix before next major RN upgrade |
| medium | Standards gap — will slow down future work |
| low | Style or minor quality issue — fix when touching the file anyway |

## Resolved entries

| ID | Date resolved | PR / commit | Notes |
|----|--------------|-------------|-------|
| — | — | — | — |
