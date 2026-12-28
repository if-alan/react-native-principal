---
name: rn-scaffold
description: Scaffold a new React Native feature, screen, hook, or component following the project's established architecture (feature-first or layer-first). Runs triage, builds the scaffold, and submits it to rn-standards-critic before writing any file.
category: workflow
usage: /rn-scaffold <feature|screen|hook|component|store-slice|api-client> <name> [--feature <feature-name>] [--arch feature-first|layer-first]
personas: [principal-rn-engineer]
---

# /rn-scaffold

Generates new React Native code structure that matches the repo's existing layout and conventions. Always runs triage before writing, and always passes the proposed files through `rn-standards-critic` before writing to disk.

---

## Parse input

`$ARGUMENTS`:
- `scaffold_type` = first token: `feature | screen | hook | component | store-slice | api-client`
- `scaffold_name` = second token (PascalCase for components/screens, camelCase for hooks/utils)
- `feature_name` = value of `--feature` OR null
- `arch_override` = value of `--arch` OR null (auto-detect from codebase)

IF `scaffold_type` or `scaffold_name` is missing:
  ASK: "What do you want to scaffold? (e.g. `feature orders`, `screen OrderDetail --feature orders`, `hook useOrder --feature orders`)"
  Wait for answer; re-parse.

---

## Step 1 — Load skills and detect architecture

1. Load: `react-native-standards/SKILL.md`
2. Read `react-native-triage/SKILL.md` as a plain file, not with the Skill tool: its `model:` frontmatter could override this session's model.
3. Load `react-native-docs/SKILL.md` and follow the **Docs standard** in `react-native-triage/SKILL.md`: resolve `{docs_dir}` (it says when to STOP), say which branch you are reading, and read the repo rules (every mode, kept as `repo_rules_paths` for the critic). Do not create a docs branch before a memory or tech-debt row needs one.
4. Follow **Working standard**, including **When the standard set is absent**. If the set exists, read whichever of these exist: `{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`. Name missing ones in one line and continue. If `--feature` is set, also read `{docs_dir}/units/src/features/{feature_name}/FEATURE.md` and `MEMORIES.md` when they exist. Do not read unrelated units. If the user declines the standard set, remember `repo_docs_paths` for the critic and do not write `{docs_dir}`.
5. Detect architecture: check `src/features/` vs `src/` top-level directories. IF `arch_override` is set, use it. Read the matching `react-native-standards/references/architecture-*.md`.
6. Read `package.json` and 2–3 existing units of the same type: the router and where its routes live (`app/` or `src/app/`), query and store libraries, API client, styling, export style, file naming, and where tests sit.

Declare: `Architecture: feature-first | layer-first | mixed`

---

## Step 2 — Triage

Run triage (Steps 1–4 of `react-native-triage/SKILL.md`) for this scaffold:
- Classification: `GREENFIELD` (new module in an existing project)
- Scope: the files that will be created or updated
- Blast radius: any existing file that imports or wires the new file (e.g. navigation config, store root, API client index)

Output triage report. IF blockers exist → stop and ask. Otherwise ask exactly: `Proceed with this scope? (yes / adjust)` and wait. `adjust` → take the user's changes, show the report again, and ask the same question. Go to Step 3 only after `yes`.

---

## Step 3 — Design the scaffold

Match the libraries, naming, and layout found in Step 1. The paths below are the default: when existing units use other folders or names, follow those. When a repo rule disagrees with the existing code, use the user's answer from **Rule vs code** (Docs standard in `react-native-triage/SKILL.md`). Never add a dependency the triage report does not list under `New mechanisms`.

### `feature`
```
src/features/{name}/
  screens/{Name}Screen.tsx
  hooks/use{Name}.ts
  types.ts
```
Add `components/` or `store/` only when the first file for it exists. In layer-first, put the same files in `src/screens/`, `src/hooks/`, and `src/types/`.

### `screen`
- Feature-first: `src/features/{feature_name}/screens/{Name}Screen.tsx`
- Layer-first: `src/screens/{Name}Screen.tsx`
- Expo Router: also the route file in the repo's route folder and group, a thin default re-export of the screen component
- React Navigation: also the route's param type and its registration in the navigator

### `hook`
- Feature-first: `src/features/{feature_name}/hooks/use{Name}.ts`
- Layer-first: `src/hooks/use{Name}.ts`
- Server data: a `useQuery` or `useMutation` skeleton in the repo's query library, by name (`fetch`/`get` → query; `create`/`update`/`delete`/`submit` → mutation). Pass the query `signal` to the API client when it accepts one
- A subscription, timer, or listener is cleaned up in the effect that starts it

### `component`
- Shared: `src/shared/components/{Name}.tsx` (or `src/components/{Name}.tsx`)
- Feature: `src/features/{feature_name}/components/{Name}.tsx`

### `store-slice`
- `src/features/{feature_name}/store/{name}Slice.ts` (feature-first)
- `src/store/{name}Slice.ts` (layer-first)

### `api-client`
- `src/lib/api/{name}.ts` — typed facade over fetch or Axios

For each file, generate idiomatic TypeScript code:
- Strict types, no `any`
- Named exports; default exports only for Expo Router route files
- Props interface for components
- No manual memoization in new code
- `testID` and, without visible text, `accessibilityLabel` on interactive elements
- Loading, empty, and error states on a screen that reads server data
- A matching test file with at least one behaviour test, when the repo has a test setup: `{name}.test.tsx` or `{name}.test.ts`, where existing tests sit

---

## Step 4 — Standards critique

Before writing a single file, invoke `agents/rn-standards-critic.md` with:
```
diff_or_files:    [the proposed file paths and contents]
deleted_in_scope: null
product_path:     {docs_dir}/PRODUCT.md (if it exists, else null)
structure_path:   {docs_dir}/STRUCTURE.md (if it exists, else null)
tech_path:        {docs_dir}/TECH.md (if it exists, else null)
tech_debt_path:   {docs_dir}/TECH_DEBT.md (if it exists, else null)
feature_path:     [the unit FEATURE.md read in Step 1, else null]
stack_radar_path: react-native-standards/references/stack-radar.md
memories_path:    [{docs_dir}/MEMORIES.md if it exists, plus the unit MEMORIES.md read in Step 1]
repo_rules_paths: [repo rule files from the Docs standard, in every mode; null only when none exist]
repo_docs_paths:  [paths read for a repo-doc fallback, else null]
session_accepted: [findings accepted for this session when no docs can be written, including a **Rule vs code** choice, else null]
deferred_items:   [findings the user chose `defer`, blockers included, as file + issue, else null]
check_results:    null
triage_report:    [from Step 2]
design_elements:  [the element table from Step 2 when scaffolding from a design link, else null]
architecture:     [declared in Step 1]
mode:             pre-scaffold
```

IF `BLOCKED` → show blockers. Offer only to adjust the design, then re-run the critic. Write no files.
IF `APPROVED_WITH_WARNINGS` → show each warning with its recommendation (**What to fix now** in `react-native-triage/SKILL.md`). Ask: "Warnings: for each, choose fix / intentional / defer."
  - `fix` → adjust the design, then re-run the critic (at most two runs, below). Write no files until it is approved.
  - `intentional` → Memory gate (`/rn-implement` Step 5).
  - `defer` → add a `TECH_DEBT.md` row (`/rn-implement` Step 6) and add it to `deferred_items`.
  When no item is `fix`, proceed with the scaffold.
  Mixed answers: apply them in the order of `react-native-triage/references/findings.md` (memory gate, defer, fix; one critic run after all answers).
IF `APPROVED` → proceed.

At most two critic runs per scaffold. If the second verdict is still `BLOCKED`, show what is left and stop without writing files until the user decides. When the second verdict has warnings only, apply the ones marked `fix` without a third run, then write the files.

---

## Step 5 — Write files & verify

Write the scaffold files. Print each path as it is created.

Then run the **Checks** on the new files (`react-native-triage/references/checks.md`) and report the exact results.

IF this run wrote a memory or a tech-debt row, follow **After writing** in `react-native-docs/SKILL.md`.

---

## Step 6 — Summary

```
Scaffolded: {scaffold_type} "{scaffold_name}"

Created / updated files:
  {list}

Checks:
  {each command with its result}

Next steps:
  - Implement the TODOs inside each file.
  - Optional: use /rn-implement for the business logic, for triage and a critic review.
  - Check the new screen on iOS and Android.   (screen or feature)
```

---

## Flags

| Flag | Description |
|------|-------------|
| `--feature <name>` | Feature directory to place the scaffold in (feature-first only) |
| `--arch <style>` | Override architecture detection: `feature-first` or `layer-first` |

---

## Boundaries

- Never write scaffold files before the critic returns `APPROVED` or `APPROVED_WITH_WARNINGS` with user consent.
- Generate idiomatic, typed code — never generate empty shells with no TypeScript structure.
- Follow the architecture detected in the repo; never impose a different layout.

$ARGUMENTS
