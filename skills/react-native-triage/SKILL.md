---
name: react-native-triage
description: Mandatory pre-implementation gate for all React Native code changes. Classifies the request, establishes scope, maps the blast radius, applies the Scope Ceiling and Quality Floor, and outputs SCOPE_IN / SCOPE_OUT / DEFERRED before any code is written. Always load this skill before implementing any RN task.
---

# React Native Triage

**Load this skill before writing or modifying any React Native code.** Triage is a gate, not an estimate. Output must be confirmed or adjusted before implementation begins.

Resolve `{docs_dir}` with `react-native-docs/scripts/rn-docs-dir.sh --read` (`react-native-docs/SKILL.md`, Docs location) before this skill's steps. Follow **Working standard** in that skill, including **When the standard set is absent**. If the set exists, read `{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md` when each exists. Name any that are missing in one line and continue. After the blast radius is known, also read unit `FEATURE.md` and `MEMORIES.md` that apply. Entries with `status: confirmed` on this docs branch are ground truth. A memory that lives only on another docs branch is not. If he declined the standard set, the repo docs from that offer are the standard for this session. Do not write `{docs_dir}`.

---

## Step 1 — Classify the request

Assign the request to exactly one category:

| Category | Description |
|----------|-------------|
| `GREENFIELD` | New project or new module with no existing code constraints |
| `FEATURE` | Adding new user-facing behaviour to an existing codebase |
| `BUGFIX` | Correcting incorrect behaviour; no intentional scope expansion |
| `REFACTOR` | Structural improvement; no user-facing behaviour change |
| `MIGRATION` | Moving from one library/pattern to another (e.g. bridge → New Arch, Redux → Zustand) |
| `DOCS` | Documentation only; no production code change |

Declare: `Classification: <category>`.

---

## Step 2 — Establish the scope contract

Extract a precise scope statement from the ticket, PR description, or prompt.

**SCOPE_IN** — work that directly delivers the stated outcome.
**SCOPE_OUT** — work that is adjacent or would improve the codebase but is not required by the request.
**DEFERRED** — work that must eventually happen but is explicitly not part of this change; record in `{docs_dir}/TECH_DEBT.md`.

If the scope is ambiguous, ask one clarifying question before proceeding. Do not assume scope.

Output: a scope statement listing the specific files, components, or behaviours that are in scope.

---

## Step 3 — Map the blast radius

List every file or module that must be touched to complete the SCOPE_IN work, plus their direct consumers.

```
Blast radius:
  Modified:  features/orders/hooks/useOrder.ts
             features/orders/screens/OrderDetailScreen.tsx
  Consumers: features/orders/screens/OrderListScreen.tsx (reads same query key)
```

Anything outside this list is SCOPE_OUT by default. If a consumer is affected but fixing it is out of scope, add it to DEFERRED.

After listing the blast radius, read unit docs under `{docs_dir}` that apply. Do not read unrelated units.

- `{docs_dir}/units/<p>/FEATURE.md` and `MEMORIES.md` apply when `<p>` is the directory of a blast-radius file, or an ancestor of that directory.
- `{docs_dir}/flows/<slug>/FEATURE.md` and `MEMORIES.md` apply when a blast-radius path matches the `Scope` glob of a row in that flow's `MEMORIES.md`.

If only one of the two files exists, read that one. Those `confirmed` memories are ground truth for Steps 4–6. Do not contradict an applicable `FEATURE.md`. Do not search the app repo for `**/docs/MEMORIES.md`.

---

## Step 4 — Apply Scope Ceiling and Quality Floor

**Scope Ceiling (breadth):** The change set is exactly the blast radius above. No additional files are touched, even if they would benefit from cleanup. Opportunistic improvements go in DEFERRED.

**Quality Floor (depth):** Every line added or modified must meet the project docs that exist and the rules in `react-native-standards/SKILL.md`. The docs beat the skill. Specifically:
- No frozen or deprecated API (see `references/stack-radar.md` Frozen/Deprecated section)
- No pattern on the time-bomb list
- TypeScript strict — no `any` without a comment
- The change must not introduce a future migration obligation
- Do not contradict `{docs_dir}/PRODUCT.md` or an in-scope `FEATURE.md`
- Place new files where `{docs_dir}/STRUCTURE.md` says they belong
- Do not implement an open `{docs_dir}/TECH_DEBT.md` item unless the ticket names it
- Project rules in `{docs_dir}/TECH.md` apply. The Stack section is inventory, not extra rules
- On a repo-doc fallback, do not contradict the repo docs read for this session. `AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, and `.claude/rules/` win over README, `docs/`, and ADRs

**The gap:** Every deviation between the file's current state and the Quality Floor that falls outside the Scope Ceiling becomes a DEFERRED entry.

---

## Step 5 — Time-bomb guard

Scan the `references/stack-radar.md` "Frozen / Deprecated" table. If any file in the blast radius uses a frozen item AND the required change would preserve that usage:

1. Flag the frozen usage explicitly.
2. If fixing it is within the blast radius, fix it (Quality Floor applies).
3. If fixing it would widen scope beyond the blast radius → **stop and ask** (see escape hatch below).

Never introduce new usage of a frozen or deprecated item, even when it is the fastest path.

---

## Step 6 — Check memories

Re-read `{docs_dir}/MEMORIES.md` and every unit MEMORIES.md selected in Step 3. For each finding in the blast radius:

- If a `confirmed` memory in any of those files covers a deviation from standard → classify that deviation as `INTENTIONAL`, do not flag it or add it to TECH_DEBT.
- If no memory covers a deviation that looks deliberate → add it to the triage output as `POSSIBLE_INTENTIONAL` and ask the user before flagging it.

---

## Step 7 — Output the triage report

```
## Triage Report

Classification: <category>

Scope statement:
  <one sentence describing what this change delivers>

SCOPE_IN:
  - <file or behaviour>

SCOPE_OUT (not touched):
  - <file or improvement> — reason: <why it is out of scope>

DEFERRED → {docs_dir}/TECH_DEBT.md:
  - <file:line> <issue> — standard: <what should replace it>

Time-bomb findings:
  - <item> in <file:line> — status: <BLOCKED | WITHIN_SCOPE | DEFERRED>

Intentional deviations (from app or unit MEMORIES.md):
  - <memory id> — <scope> — <memory text> — <file>

Ready to implement: YES | NO (see blocker below)
```

---

## Escape hatch — stop and ask

When the Quality Floor cannot be met inside the Scope Ceiling, stop immediately and present both options to the user. Do not choose.

```
BLOCKER: <file:line> uses <frozen API>.
Fixing it to meet the Quality Floor requires touching <additional files>.

Option A — Widen scope:
  Also modify <additional files>. Estimated additional change: <description>.

Option B — Contained workaround:
  Implement the minimum fix that does not worsen the frozen usage,
  and add this DEFERRED entry to {docs_dir}/TECH_DEBT.md
  (on a repo-doc fallback, keep it in the report only; do not create the file):
    <file:line> — migrate from <frozen API> to <replacement>

Which do you prefer?
```

Wait for the answer. Do not proceed with implementation until the user chooses.

---

## After implementation

When you tell the agent that a finding is intentional, the agent appends a `confirmed` memory (creating the file from the template if it does not exist):

- Entire SCOPE_IN contained in one `<p>` that already has `{docs_dir}/units/<p>/FEATURE.md` or `{docs_dir}/units/<p>/MEMORIES.md` → `{docs_dir}/units/<p>/MEMORIES.md`. Use `{docs_dir}/flows/<slug>/MEMORIES.md` when every SCOPE_IN path matches that file's Scope globs and the flow file already exists.
- Otherwise → `{docs_dir}/MEMORIES.md`

Run `rn-docs-dir.sh --write` before creating or editing those files. Run `--init` only after Abu Faruq agrees (`react-native-docs/SKILL.md`). Ids are per file, per branch. On a repo-doc fallback, keep the confirmed intent in the report only. Do not create `{docs_dir}`.

```markdown
| M-NNN | YYYY-MM-DD | <scope glob> | deliberate-deviation | confirmed | <one-line description> | <file:line> |
```

This prevents the same item from being re-flagged in future triage sessions.

---

## When this skill applies

Load before any RN code change. Greenfield projects follow a lighter version: Steps 1, 2, and 4 are required; Steps 3, 5, and 6 are abbreviated because there is no existing blast radius or memory.
