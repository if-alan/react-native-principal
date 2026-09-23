---
name: rn-docs
description: Author or update the project documentation set for a React Native / Expo project. Runs the discovery scan, dispatches rn-codebase-analyzer agents in parallel for brownfield analysis, and writes or updates docs/ files following the no-overwrite contract. Supports --scope for feature-scale FEATURE.md.
category: workflow
usage: /rn-docs [--greenfield | --brownfield] [--docs-dir <path>] [--expand <flow-name>] [--scope <path-or-slug>]
personas: [principal-rn-engineer]
---

# /rn-docs

Builds or updates the documentation set for a React Native project. Follows the discovery-before-authoring protocol — never overwrites a file without proposing a diff and getting approval.

Without `--scope`: writes three required app files (`docs/PRODUCT.md`, `docs/STRUCTURE.md`, `docs/TECH.md`). Creates `docs/MEMORIES.md` and `docs/TECH_DEBT.md` only when there is something to record. Never auto-creates unit `FEATURE.md` files.

With `--scope`: writes `<unit>/docs/FEATURE.md` plus lazy unit `MEMORIES.md`. Does **not** regenerate app `STRUCTURE.md` or `TECH.md`. Patches the `PRODUCT.md` flow index only (status `documented-at <path>`). `TECH_DEBT.md` stays the app ledger.

---

## Parse input

`$ARGUMENTS`:
- `mode = GREENFIELD` IF `--greenfield`, `BROWNFIELD` IF `--brownfield`, ELSE auto-detect (see Step 1)
- `docs_dir` = value of `--docs-dir` OR `docs/` at project root — relocates **app** docs only
- `expand_flow` = value of `--expand` OR null
- `scope_arg` = value of `--scope` OR null
- `scoped = true` IF `scope_arg` is set, ELSE `false`

`--docs-dir` and `--scope` are independent. `--scope` sets the unit docs location; `--docs-dir` does not move unit files.

---

## Step 1 — Detect project and mode

1. Confirm this is a React Native / Expo project: look for `react-native` in `package.json`. IF not found, STOP: "No React-Native project detected. Run from the project root."
2. IF `mode` not set: check if `docs/` or `src/` exists with meaningful content. Non-empty `src/` + no docs → `BROWNFIELD`. No `src/` → `GREENFIELD`.
3. Read `package.json` for `react-native` and `expo` versions.
4. Read `app.json` / `app.config.ts` for project name and bundle ID.

---

## Step 2 — Load skills

1. Load: `react-native-docs/SKILL.md`
2. Load: `react-native-standards/SKILL.md`
3. Read: `react-native-standards/references/stack-radar.md`

---

## Step 3 — Resolve `--scope`

IF `scoped = false` → skip this step. Set `unit_path`, `unit_docs_dir`, `unit_type`, `file_list`, `unit_feature_md`, `unit_memories_md` to null.

IF `scoped = true`:

### 3a — Existing directory

IF `scope_arg` is an existing directory (relative to project root or absolute):

1. Normalize to a path relative to `project_root`. Call it `unit_path`.
2. Let `basename` be the last path segment. Let `parent` be the parent directory.

**Refuse — not feature scale** (STOP with the message below):

- `basename` is one of `screens`, `hooks`, `components`, `lib`, `store`, `types`, `constants`, `assets` AND `parent` is `src/`, `src/shared/`, project root, or equivalent top-level source root.
- `basename` is `app` AND the path is the Expo Router root with no nested segment.
- `basename` is `features` AND `unit_path` contains more than one child feature directory.

Message: `` `--scope {path}` is a top-level layer (or the whole features tree), not a feature. Pass a nested folder (e.g. `src/features/orders`) or a flow slug (e.g. `orders`). ``

3. `unit_docs_dir` = `{unit_path}/docs`
4. `unit_type` = `feature_module` IF a path segment is `features` AND `basename` is not `features`; ELSE `layer_directory` (shared capability folder).
5. `file_list` = null (analyzer walks `unit_path`).

### 3b — Flow slug (not a directory)

IF `scope_arg` is **not** an existing directory:

1. Sanitize to a slug: lowercase, spaces to hyphens. Call it `slug`.
2. Derive name variants: `pascal` (e.g. `orders` → `Order`, `order-detail` → `OrderDetail`), `hook` = `use` + `pascal`.
3. Build `file_list` by glob, excluding `node_modules`, `.expo`, `android`, `ios`:
   - `**/{pascal}*`
   - `**/{hook}*`
   - `**/{slug}*`
   Deduplicate. Keep source files (`.ts`, `.tsx`, `.js`, `.jsx`).
4. IF `file_list` is empty → STOP: "No files matched slug `{slug}`. Pass an existing directory or a slug that matches screens, hooks, or API files."
5. IF `file_list` has more than 80 files → STOP: "Slug `{slug}` matched {n} files — too broad for feature scale. Pass a directory instead."
6. `unit_docs_dir` = `docs/flows/{slug}` (always under project `docs/flows/`, **not** under `--docs-dir`)
7. `unit_path` = `project_root` (constrained by `file_list`)
8. `unit_type` = `route_group`

### 3c — Unit doc paths

- `unit_feature_md` = `{unit_docs_dir}/FEATURE.md`
- `unit_memories_md` = `{unit_docs_dir}/MEMORIES.md`

IF `{docs_dir}/PRODUCT.md` (app) does not exist: continue, but warn: "App docs are missing (`{docs_dir}/PRODUCT.md`). Writing unit FEATURE.md only. Run `/rn-docs` without `--scope` for the app map." Do **not** silently run a full app `/rn-docs`.

---

## Step 4 — Discovery scan

Scan for existing documentation (see `react-native-docs/SKILL.md` discovery scan section).

IF `scoped = true`, also scan `unit_docs_dir` and existing `**/docs/FEATURE.md`.

For each hit, classify as `ADOPT`, `EXTEND`, or `CONFLICT`.

IF `CONFLICT` found → surface to user. Ask which source takes precedence before continuing.

IF `scoped = false` AND legacy filenames exist (`docs/BUSINESS_FLOWS.md`, `docs/ARCHITECTURE.md`, `docs/STANDARDS.md`, `docs/STACK.md`) → treat them as sources to fold into PRODUCT / STRUCTURE / TECH. Show diffs. Ask before deleting the old files.

Skip legacy folding when `scoped = true`.

Output a brief discovery summary:
```
Discovery:
  ADOPT:   [list of files]
  EXTEND:  [list of files]
  MISSING: [list of required doc files not found]
  CONFLICT: [list of disagreements — user must resolve]
  LEGACY:  [old filenames to fold, if any]
```

When `scoped = true`, `MISSING` refers to `unit_feature_md`, not the three app files.

---

## Step 5 — Analyse codebase (brownfield) or gather requirements (greenfield)

### BROWNFIELD — scoped (`scoped = true`)

Dispatch **one** `agents/rn-codebase-analyzer.md`. Send:

- `unit_path`, `unit_type`, `project_root`
- `file_list` (the list from Step 3, or null)
- `rn_version`, `expo_sdk`
- `stack_radar_path`, `tech_path` (`{docs_dir}/TECH.md` if it exists, else null)
- `memories_path`: a list of existing files among `{docs_dir}/MEMORIES.md` and `unit_memories_md`; or null if neither exists

Do not dispatch analyzers for other modules.

### BROWNFIELD — full project (`scoped = false`)

1. Identify route groups (Expo Router `app/` segments) or top-level feature/layer directories.
2. Dispatch `agents/rn-codebase-analyzer.md` in parallel — **one agent per group or module**. Send each:
   - `unit_path`, `unit_type`, `project_root`
   - `file_list`: null
   - `rn_version`, `expo_sdk`
   - `stack_radar_path`, `tech_path`, `memories_path` (list: app `MEMORIES.md` plus that unit's `docs/MEMORIES.md` if it exists)
3. Collect all YAML results.

### GREENFIELD — scoped

Ask: "Describe this unit's domain, primary users, and the journeys it owns (3–5 sentences is enough). Do not describe the rest of the app."

Use the answer to populate `FEATURE.md` only.

### GREENFIELD — full project

Ask: "Describe the app's domain, primary users, and the main user journeys (3–5 sentences is enough)."

Use the answer to populate the required app templates. `docs/PRODUCT.md` is authored from requirements; it becomes the acceptance-criteria source. Do not create FEATURE.md files.

---

## Step 6 — Merge and author docs

### 6a — Scoped mode (`scoped = true`)

Do **not** write or regenerate `{docs_dir}/STRUCTURE.md` or `{docs_dir}/TECH.md`.

**FEATURE.md** (`unit_feature_md`) — merge the analyzer YAML (or greenfield answers) into `react-native-docs/templates/FEATURE.md`:
  - Domain (one paragraph for this unit)
  - Unit flow index
  - Unit-level mermaid
  - Per-flow blocks (same shape as PRODUCT flow blocks)
  - Shape: directory tree of the unit, dependency rules
  - Open questions
  - No Stack section. No copy of app-wide domain.

IF `expand_flow` is set → write a full block for that flow inside FEATURE.md even if it is `indexed-only`.

Apply the no-overwrite contract (FEATURE.md is co-owned).

**PRODUCT.md** — IF `{docs_dir}/PRODUCT.md` exists: propose an index-only patch (show diff; ask — co-owned):
  - For each flow in the unit YAML: set Status to `documented-at {unit_feature_md}` (add a row if the flow is missing).
  - Do **not** add or update `## Flow:` blocks in PRODUCT.md.
  - Do **not** rewrite domain overview, navigation mermaid, or open questions.

IF `{docs_dir}/PRODUCT.md` does not exist: skip the patch (already warned in Step 3).

**TECH_DEBT.md** — IF analyzer YAML has any `tech_debt` items: merge into `{docs_dir}/TECH_DEBT.md` (app ledger). Create from template if missing. IF no items → do not create the file. Never write tech-debt into the unit folder.

**MEMORIES.md (unit)** — collect `inferred_memories` from the analyzer YAML. Propose each one (same prompt as full mode). Write confirmed/inferred rows to `unit_memories_md`, not the app file. Preserve existing `confirmed` entries. IF nothing was confirmed and the unit file does not exist → do not create it.

### 6b — Full project (`scoped = false`)

For each **required** app file (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`):

1. IF file does not exist → create from template.
2. IF file exists AND is `agent-owned` → regenerate.
3. IF file exists AND is `co-owned` or `human-owned` → show diff and ask for approval before writing.

**PRODUCT.md** — merge flow YAML from all analyzers. Follow `react-native-docs/templates/PRODUCT.md`:
  - Domain overview (one paragraph)
  - Flow index table
  - One system-level mermaid diagram
  - Per-flow blocks for primary flows (target ≤15 blocks; ask which to expand beyond that)
  - Consolidated open questions

Before writing a flow block: scan `**/docs/FEATURE.md` (feature folders, shared modules, `docs/flows/`). IF a FEATURE.md already covers that flow → set index status to `documented-at <path>` and **do not** write a PRODUCT flow block for it.

IF `expand_flow` is set:
  - IF that flow is `documented-at <path>` → STOP and tell the user to run `/rn-docs --scope` on that unit instead of expanding into PRODUCT.md.
  - ELSE write a full block for that flow even if it is `indexed-only`.

Never auto-create FEATURE.md files in full-project mode.

**STRUCTURE.md** — merge module shape YAML from all analyzers into the template. Fill: layout style, directory map, layer/feature boundaries, dependency rules, navigation topology, state ownership, data flow. Do not duplicate PRODUCT domain text.

**TECH.md** — write project-rule **overrides only** (not a copy of `react-native-standards`). If none, keep `None — skill defaults apply.` Populate the Stack section from `package.json` versions + stack-radar diff. Mark each dependency's radar status. (The Stack section is also regenerated by `/rn-radar`.)

**TECH_DEBT.md** — IF analyzer YAML has any `tech_debt` items: create from template if missing, then merge. Assign IDs (`TD-0001`, …). Sort by priority descending. IF no items → do not create the file.

**MEMORIES.md (app)** — collect `inferred_memories` from all analyzer YAML. Propose each one:
  ```
  Proposed memory (inferred):
    Scope: {scope}
    Type:  {type}
    Memory: {memory}
    Evidence: {evidence}
    Confidence: {confidence}

  Confirm? (yes / no / adjust)
  ```
  IF the memory's `scope` is contained in one unit that already has FEATURE.md or unit MEMORIES.md → prefer that unit file. ELSE write to `{docs_dir}/MEMORIES.md`.
  IF the user confirms at least one entry, or the target file already exists: write `confirmed` rows and keep unconfirmed `inferred` rows that were not rejected. Preserve all existing `confirmed` entries. IF nothing was confirmed and the file does not exist → do not create it.

---

## Step 7 — Summary

Print:
```
/rn-docs complete

Mode: {full | scoped (--scope {scope_arg} → {unit_docs_dir})}

Files written:
  {list of created/updated files with change type: created | updated | skipped}

Pending confirmations:
  {list of proposed memory entries not yet confirmed}
  {list of file diffs awaiting approval}

Next steps:
  - Review written files and adjust anything machine-generated that does not match your intent.
  - Confirm or reject proposed memories above.
  - {IF scoped: Run /rn-docs without --scope if the app map is still missing.}
  - {IF full: Run /rn-docs --scope <feature> to document a unit next to its code.}
  - Run /rn-radar to refresh the Stack section in docs/TECH.md.
```

---

## Flags

| Flag | Description |
|------|-------------|
| `--greenfield` | Skip brownfield analysis; gather requirements interactively |
| `--brownfield` | Force brownfield mode even for a fresh checkout |
| `--docs-dir <path>` | Write **app** docs to a custom path instead of `docs/` |
| `--expand <flow>` | Write a full block for a flow currently listed as `indexed-only` (FEATURE.md when scoped; PRODUCT.md otherwise, unless `documented-at`) |
| `--scope <path-or-slug>` | Feature-scale docs. Existing dir → `<dir>/docs/FEATURE.md`. Slug → `docs/flows/<slug>/FEATURE.md`. Refuses bare top-level layers. |

---

## Boundaries

- Never overwrite `human-owned` files without showing a diff and getting approval.
- Never mark an inferred memory as `confirmed` without user approval.
- Never fabricate business rules, file paths, or citations. If uncertain, use `[inferred]` or add to open questions.
- Never author an empty `MEMORIES.md` or `TECH_DEBT.md`.
- Dispatch analyzers in parallel when `scoped = false`; do not process modules serially.
- Never regenerate app `STRUCTURE.md` or `TECH.md` in scoped mode.
- Never auto-write all FEATURE.md files during a full `/rn-docs`.
- Never document a top-level layer (`screens/`, `hooks/`, `components/`, `lib/`, …) as a feature.
- Never duplicate a FEATURE.md flow block into PRODUCT.md. Index with `documented-at <path>` instead.

$ARGUMENTS
