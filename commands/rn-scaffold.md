---
name: rn-scaffold
description: Scaffold a new React Native feature, screen, hook, or component following the project's established architecture (feature-first or layer-first). Runs triage, builds the scaffold, and submits it to rn-standards-critic before writing any file.
category: workflow
usage: /rn-scaffold <type> <name> [--feature <feature-name>] [--arch feature-first|layer-first]
personas: [principal-rn-engineer]
---

# /rn-scaffold

Generates new React Native code structure from first principles. Always runs triage before writing, always passes output through `rn-standards-critic` before committing.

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
2. Load: `react-native-triage/SKILL.md`
3. Load `react-native-docs/SKILL.md` (Docs location and Working standard). Run `react-native-docs/scripts/rn-docs-dir.sh --project "<project-root>" --read`. On `detached`, STOP. `{docs_dir}` may be empty when `state=no-repo`, `unconfigured`, `missing`, or `new-branch` with no default worktree yet; say which branch you are reading. Do not create a docs branch from scaffold.
4. Follow **Working standard**, including **When the standard set is absent**. If the set exists, read whichever of these exist: `{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`. Name missing ones in one line and continue. If `--feature` is set, also read `{docs_dir}/units/src/features/{feature_name}/FEATURE.md` and `MEMORIES.md` when they exist. Do not read unrelated units. If he declines the standard set, remember `repo_docs_paths` for the critic and do not write `{docs_dir}`.
5. Detect architecture: check `src/features/` vs `src/` top-level directories. IF `arch_override` is set, use it.

Declare: `Architecture: feature-first | layer-first`

---

## Step 2 — Triage

Run triage (Steps 1–4 of `react-native-triage/SKILL.md`) for this scaffold:
- Classification: `GREENFIELD` (new module in an existing project)
- Scope: the files that will be created
- Blast radius: any existing file that imports the new file (e.g. navigation config, store root)

Output triage report. IF blockers exist → stop and ask.

---

## Step 3 — Design the scaffold

Based on `scaffold_type`, `scaffold_name`, and the detected architecture, design the file set:

### `feature`
```
src/features/{name}/
  screens/       (empty, with placeholder screen)
  components/    (empty)
  hooks/         (placeholder hook file)
  types.ts       (placeholder)
```

### `screen`
- Feature-first: `src/features/{feature_name}/screens/{Name}Screen.tsx`
- Layer-first: `src/screens/{Name}Screen.tsx`
- Expo Router route: `app/(app)/{route-name}.tsx` that re-exports the screen component

### `hook`
- Feature-first: `src/features/{feature_name}/hooks/use{Name}.ts`
- Layer-first: `src/hooks/use{Name}.ts`
- Generates TanStack Query `useQuery` or `useMutation` skeleton based on name heuristic (`fetch`/`get` → query; `create`/`update`/`delete`/`submit` → mutation)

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
- Named exports
- Props interface for components
- `useCallback` and stable refs where needed
- Placeholder `testID` on interactive elements
- A matching test file skeleton: `{name}.test.tsx` or `{name}.test.ts`

---

## Step 4 — Standards critique

Before writing a single file, invoke `agents/rn-standards-critic.md` with:
```
diff_or_files:    [the proposed file contents as a virtual diff]
product_path:     {docs_dir}/PRODUCT.md (if it exists, else null)
structure_path:   {docs_dir}/STRUCTURE.md (if it exists, else null)
tech_path:        {docs_dir}/TECH.md (if it exists, else null)
tech_debt_path:   {docs_dir}/TECH_DEBT.md (if it exists, else null)
feature_path:     [{docs_dir}/units/src/features/{feature_name}/FEATURE.md if --feature was set and that file exists, else null]
stack_radar_path: react-native-standards/references/stack-radar.md
memories_path:    [{docs_dir}/MEMORIES.md if it exists, plus {docs_dir}/units/src/features/{feature_name}/MEMORIES.md if --feature was set and that file exists]
repo_docs_paths:  [paths read for a repo-doc fallback, else null]
triage_report:    [from Step 2]
mode:             pre-scaffold
```

IF `BLOCKED` → show blockers. Ask whether to adjust design or proceed anyway.
IF `APPROVED_WITH_WARNINGS` → show warnings. Ask: "Proceed? (yes / adjust)"
IF `APPROVED` → proceed.

---

## Step 5 — Write files

Write the scaffold files. Print each path as it is created.

IF Expo Router is in use and a screen was scaffolded, remind:
```
Remember to register the route in your Expo Router file structure if needed.
```

---

## Step 6 — Summary

```
Scaffolded: {scaffold_type} "{scaffold_name}"

Created files:
  {list}

Next steps:
  - Implement the TODOs inside each file.
  - Run /rn-triage before implementing business logic.
  - Run tests: jest {test file paths}
```

---

## Flags

| Flag | Description |
|------|-------------|
| `--feature <name>` | Feature directory to place the scaffold in (feature-first only) |
| `--arch <style>` | Override architecture detection: `feature-first` or `layer-first` |

---

## Boundaries

- Never write files before the critic returns `APPROVED` or `APPROVED_WITH_WARNINGS` with user consent.
- Generate idiomatic, typed code — never generate empty shells with no TypeScript structure.
- Follow the architecture detected in the repo; never impose a different layout.

$ARGUMENTS
