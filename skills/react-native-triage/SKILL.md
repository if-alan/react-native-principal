---
name: react-native-triage
description: Triage gate for a React Native / Expo code change. Classifies the request, establishes scope, maps the blast radius, applies the Scope Ceiling, Complexity Ceiling, and Quality Floor, and outputs SCOPE_IN / SCOPE_OUT / DEFERRED before any code is written. Use when the user asks for triage or scope, or when a workflow such as /rn-implement or /rn-scaffold calls it.
model: opus
---

# React Native Triage

**Run triage when the user asks for triage or scope, or when a workflow such as `/rn-implement` or `/rn-scaffold` calls it.** When it runs, it is a gate, not an estimate: the output must be confirmed or adjusted before implementation begins. Only `/rn-implement` in auto mode may accept a report without asking, by the scope test in `references/auto-mode.md`.

To run the full workflow (triage, implementation, critic, memories, optional code review, acceptance criteria), use `/rn-implement`. This skill alone stops after the triage report.

Resolve the docs folder and follow the **Docs standard** below before this skill's steps.

## Docs standard

This section also applies on its own, without the triage steps. Then ask any question it raises before the first edit.

`react-native-docs/SKILL.md` defines where project docs live and how they bind: **Docs location**, **Working standard** (read set, **What wins**, **When the standard set is absent**), and **After writing**. Follow it. This section adds only what triage needs.

Resolve `{docs_dir}` from the project root:

```bash
bash "<react-native-docs>/scripts/rn-docs-dir.sh" --project "<project-root>" --read
```

| Result | What to do |
|---|---|
| `mode=external`, `docs_dir` set | Read the read set. With `state=new-branch`, say it comes from the `reading_from` branch |
| `mode=external`, `docs_dir` empty, or `mode=unconfigured` / `missing` | No docs to read. Follow **When the standard set is absent** |
| `mode=detached` | STOP. Do not read or write agent docs |
| `mode=not-git` | Continue only for a greenfield app that is not a git repo yet, and keep memories and tech debt in the report. Otherwise STOP |
| any other `mode`, or the script cannot be found | Say so. Do not assume project docs exist, and do not write any |

An explicit `--docs-dir <path>` on this run replaces the script: `{docs_dir}` is that path.

**Repo rules** (every mode): read the rule files that exist at the project root and the git root: `AGENTS.md`, `CLAUDE.md`, `.cursor/rules/**`, `.claude/rules/**`. Keep the list as `repo_rules_paths` and pass it on every critic call.

**Repo-doc fallback**: when the user declines the standard set, read `references/repo-doc-fallback.md` (in this skill's folder) now and follow it. If you cannot find it, use the repo rules and the repo docs from the offer, and write no agent docs.

**Rule vs code**: when the change creates a file, and a repo rule and most existing code of that kind disagree on its location or its shape (naming, exports, what shares a file), ask the user which to follow before you show the triage report. Quote the rule with its file and line, and name the existing files that differ. If a `confirmed` memory already answers it, follow the memory and do not ask.
- The rule → the new files follow the rule.
- The code → the new files follow the code. Record the choice with the Memory Gate (`/rn-implement` Step 5; see **Rule vs code entry** in its file) before the first critic call. The recorded choice beats that rule within its Scope.

**Writes**: only the Memory Gate and `TECH_DEBT.md` rows (`/rn-implement` Step 6) write to docs. Before the first write:

1. Run `rn-docs-dir.sh --write`. On `state=no-repo`, run `--init` only after the user agrees (**Creating the docs repo**). On `unconfigured` or `missing`, ask for the folder (**Folder not configured**). If the user declines either, or the script fails, say why and keep the rows in the report.
2. Use the `docs_dir` it prints from then on. It is this branch's worktree, and can differ from the folder you read.
3. When you edit a docs file, update its `last-updated`. Never overwrite a `human-owned` or `co-owned` file without a diff and approval.

---

## Running as a sub-agent

A sub-agent (`rn-triage-analyzer`, `rn-implementer`) cannot ask the user. Wherever this skill or its `references/` say to ask, offer, or stop for an answer, do not choose for the user: return `NEEDS_INPUT` with the question, its options, and the evidence, and let the caller ask.

---

## Step 1 — Classify the request

Assign the request to exactly one category:

| Category | Description |
|----------|-------------|
| `GREENFIELD` | New project or new module with no existing code constraints |
| `FEATURE` | Adding new user-facing behaviour to an existing codebase |
| `BUGFIX` | Correcting incorrect behaviour; no intentional scope expansion |
| `REFACTOR` | Structural improvement; no user-facing behaviour change |
| `MIGRATION` | Moving from one library/pattern to another (e.g. AsyncStorage → MMKV, React Navigation → Expo Router) |
| `DOCS` | Documentation only; no production code change |

Declare: `Classification: <category>`.

---

## Step 2 — Establish the scope contract

Extract a precise scope statement from the ticket, PR description, or prompt.

**Design link** (prototype, mockup, artifact, Figma, or similar) in any of them: read `references/design-source.md` (in this skill's folder) now and follow it before you write the scope. Design the screen from that source, not from the ticket text. If you cannot find the file, STOP and say so.

**SCOPE_IN** — work that directly delivers the stated outcome.
**SCOPE_OUT** — work that is adjacent or would improve the codebase but is not required by the request.
**DEFERRED** — work that must eventually happen but is explicitly not part of this change; record in `{docs_dir}/TECH_DEBT.md`.

If the scope is ambiguous, ask one clarifying question before proceeding. Do not assume scope.

Output: a scope statement listing the specific files, routes, screens, hooks, stores, or behaviours that are in scope.

---

## Step 3 — Map the blast radius

List every file that must be touched to complete the `SCOPE_IN` work, plus its direct consumers: importers, routes and deep links, readers of the same query key or store slice, persisted state shape, the `.ios` / `.android` counterpart, tests, and native config (`app.json` plugins, permissions, `ios/`, `android/`).

```
Blast radius:
  Modified:  src/features/orders/hooks/useOrder.ts
             src/features/orders/screens/OrderDetailScreen.tsx
  Consumers: src/features/orders/screens/OrderListScreen.tsx (reads the same query key)
             src/app/(app)/orders/[id].tsx (route)
```

Anything outside this list is `SCOPE_OUT` by default. If a consumer is affected but fixing it is out of scope, add it to `DEFERRED`. Name a change that needs a new native build; an over-the-air update cannot deliver it.

After listing the blast radius, if `{docs_dir}/units/` or `{docs_dir}/flows/` exists, read `references/unit-docs.md` (in this skill's folder) now and read the unit docs that apply. If you cannot find it, use **Read set** in `react-native-docs/SKILL.md`. Their `confirmed` memories are ground truth for Steps 4–6. Do not contradict an applicable `FEATURE.md`.

---

## Step 4 — Apply Scope Ceiling and Quality Floor

**Scope Ceiling (breadth):** The change set is exactly the blast radius above. No additional files are touched, even if they would benefit from cleanup. Opportunistic improvements go in `DEFERRED`.

**Complexity Ceiling (mechanism):** Build for the code that exists today. Write no code, prop, or extension point for a feature that has not been started.
A new mechanism is a context provider, a global store, a wrapper around a library, a native module or config plugin, an event bus, or a new dependency. What the repo's architecture already requires for this kind of change (a feature hook, a function in the API client, a slice in the existing store, a route file) is not a new mechanism. Write a new mechanism only after the user approves it: list each one the ticket does not name under `New mechanisms` in the report (Step 7), with the risk it covers, the simplest option without it, and what happens if it waits. The answer to the scope question approves the list. When the need appears later, stop and ask with the same three facts.

**Quality Floor (depth):** Every line added or modified must meet the repo rules, the project docs that exist, and the rules in `react-native-standards/SKILL.md`, in the order of **What wins**. Specifically:
- No frozen or deprecated API in new code (`react-native-standards/references/stack-radar.md`, Frozen / Deprecated table)
- TypeScript strict: no `any` without a justifying comment
- Subscriptions, timers, and listeners are cleaned up; async work in an effect is cancelled or ignored when it is stale
- No secrets in the JS bundle, and no tokens or PII in logs, analytics, or plain storage
- The behaviour is right on both iOS and Android, or the report says which platform is out of scope
- Do not contradict `{docs_dir}/PRODUCT.md` or an in-scope `FEATURE.md`
- Place new files where `{docs_dir}/STRUCTURE.md` says they belong
- Do not implement an open `{docs_dir}/TECH_DEBT.md` item unless the ticket names it
- Project rules in `{docs_dir}/TECH.md` apply. The Stack section is inventory, not extra rules
- On a repo-doc fallback, do not contradict the repo docs read for this session

**The gap:** Every deviation between the file's current state and the Quality Floor that falls outside the Scope Ceiling becomes a `DEFERRED` entry.

---

## Step 5 — Time-bomb guard

Scan the Frozen / Deprecated table in `react-native-standards/references/stack-radar.md`. If any file in the blast radius uses an item from it AND the required change would preserve or depend on that usage:

1. Flag the usage explicitly.
2. If fixing it is within the blast radius, fix it (Quality Floor applies).
3. If fixing it would widen scope beyond the blast radius (e.g. replacing a legacy `NativeModules` bridge for a one-line bugfix) → **stop and ask** (see Escape hatch below).

Never introduce **new** usage of a frozen or deprecated item, even when it is the fastest path. A library line that the app's installed Expo SDK or React Native version still pins is not new usage; do not upgrade it as part of another change.

---

## Step 6 — Check memories

Use `{docs_dir}/MEMORIES.md` and every unit `MEMORIES.md` selected in Step 3. For each finding in the blast radius:

- If a `confirmed` memory in any of those files covers a deviation from standard → classify that deviation as `INTENTIONAL`, do not flag it or add it to `TECH_DEBT`.
- If no memory covers a deviation that looks deliberate → add it to the triage output as `POSSIBLE_INTENTIONAL` and ask the user before flagging it.

---

## Step 7 — Output the triage report

```
## Triage Report

Classification: <category>

Scope statement:
  <one sentence describing what this change delivers>

SCOPE_IN:
  - <file, route, or behaviour>

Design source (only with a design link):
  Version: <design version, or not available>
  Read:    <file:line ranges>
  Elements:
    | ID | Element / copy / state | Source file:line | IN / OUT (reason) |
  Gaps and conflicts: <ticket vs design, or none>
  SCOPE_IN cites the element IDs (e.g. D1–D9); any plan derived from this scope carries the same IDs.

SCOPE_OUT (not touched):
  - <file or improvement> — reason: <why it is out of scope>

Blast radius:
  Modified:  <files>
  Consumers: <files>
  Platforms: <iOS and Android | one of them, and why>; native build needed: <no | yes: files>

DEFERRED → {docs_dir}/TECH_DEBT.md:
  - <file:line> <issue> — standard: <what should replace it>

New mechanisms (need your approval):
  - <mechanism> in <file> — risk: <what it covers> — simplest option: <without it> — if it waits: <what happens>

Time-bomb findings:
  - <item> in <file:line> — status: <BLOCKED | WITHIN_SCOPE | DEFERRED>

Intentional deviations (from app or unit MEMORIES.md):
  - <memory id> — <scope> — <memory text> — <file>

Ready to implement: YES | NO (see blocker below)
```

---

## Escape hatch — stop and ask

When the Quality Floor cannot be met inside the Scope Ceiling, stop immediately and present both options to the user: A (widen scope) and B (contained workaround plus a `DEFERRED` entry). Do not choose. Read `references/escape-hatch.md` (in this skill's folder) now for the message format; if you cannot find it, name the blocker, the extra files, and both options in your own words. Ask: "Which do you prefer?"

Wait for the answer. Do not proceed with implementation until the user chooses.

---

## After implementation

When the user says that a finding is intentional, read `references/memory-gate.md` (in this skill's folder) and append a `confirmed` memory as it says. If the file cannot be found, say so and keep the entry in the report only.

### What to fix now

For every finding from the critic or `/code-review`, read `references/findings.md` (in this skill's folder) now and recommend `fix` or `defer` by its rules; the user decides (in the auto mode of `/rn-implement`, `references/auto-mode.md` does). If you cannot find it, STOP and say so.

---

## When this skill applies

When the user asks for triage or scope, or when a workflow such as `/rn-implement` or `/rn-scaffold` calls it. Using the **Docs standard** alone does not start triage. Greenfield projects follow a lighter version: Steps 1, 2, and 4 are required; Steps 3, 5, and 6 are abbreviated because there is no existing blast radius or memory.
