---
name: rn-docs
description: Author or update the React Native / Expo documentation set in the external per-project docs repo. Runs the discovery scan, dispatches rn-codebase-analyzer agents in parallel for brownfield analysis, and writes or updates files under the resolved docs worktree. Supports --scope for feature-scale FEATURE.md and --merge to merge a docs branch.
category: workflow
usage: /rn-docs [--greenfield | --brownfield] [--docs-dir <path>] [--expand <flow-name>] [--scope <path-or-slug>] [--merge <branch>]
personas: [principal-rn-engineer]
---

# /rn-docs

Builds or updates the documentation set for a React Native project. Docs are written outside the app repo. Follows the discovery-before-authoring protocol — never overwrites a file without proposing a diff and getting approval.

Without `--scope`: writes three required app files (`{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`). Creates `MEMORIES.md` and `TECH_DEBT.md` only when there is something to record. Never auto-creates unit `FEATURE.md` files.

With `--scope`: writes `{docs_dir}/units/<unit>/FEATURE.md` or `{docs_dir}/flows/<slug>/FEATURE.md`, plus a lazy unit `MEMORIES.md`. Does **not** regenerate app `STRUCTURE.md` or `TECH.md`. Patches the `PRODUCT.md` flow index only (status `documented-at <path>`). `TECH_DEBT.md` stays the app ledger.

With `--merge <branch>`: merges that docs branch into the current one. No analyzer. Follow [Merge](#merge) below.

Resolve paths with `react-native-docs/SKILL.md` (Docs location). Follow **Working standard** for files that already exist. Do not use **When the standard set is absent**; this command is the `yes` path. Do not write agent docs into the app repo.

---

## Parse input

`$ARGUMENTS`:
- `mode = GREENFIELD` IF `--greenfield`, `BROWNFIELD` IF `--brownfield`, ELSE auto-detect (see Step 1)
- `docs_dir_override` = value of `--docs-dir` OR null. When set, this run bypasses `<docs-root>` and uses that path as `{docs_dir}`
- `expand_flow` = value of `--expand` OR null
- `scope_arg` = value of `--scope` OR null
- `scoped = true` IF `scope_arg` is set, ELSE `false`
- `merge_branch` = value of `--merge` OR null

`--docs-dir` and `--scope` are independent. `--scope` chooses the unit inside `{docs_dir}`; it does not place files next to source.

If `merge_branch` is set, skip Steps 1–6 and follow [Merge](#merge). `--scope` and `--expand` do not apply.

---

## Step 0 — Resolve `{docs_dir}`

1. Load `react-native-docs/SKILL.md` (Docs location and Working standard) and follow it.
2. IF `docs_dir_override` is set: `{docs_dir}` is that path. Skip the script. Continue at Step 1.
3. Run `react-native-docs/scripts/rn-docs-dir.sh --project "<project-root>" --read`.
4. IF `mode` is `unconfigured` or `missing`: ask for the folder, run the installer as the skill describes, then re-run this step. Do not write docs into the app while waiting.
5. IF `mode` is `detached` or `not-git`: STOP with the script's reason.
6. Remember `docs_dir`, `reading_from`, `state`, `project_branch`, `default_branch`, and `project_key`.
7. IF `state` is `new-branch`: say that this branch has no docs yet and that reads come from `<reading_from>`. The branch is created at the first write (Step 6), not now.

---

## Step 1 — Detect project and mode

1. Confirm this is a React Native / Expo project: look for `react-native` in `package.json`. IF not found, STOP: "No React-Native project detected. Run from the project root."
2. IF `mode` not set: check if `src/` exists with meaningful content, or if `{docs_dir}` already has `PRODUCT.md`. Non-empty `src/` and no app docs → `BROWNFIELD`. No `src/` → `GREENFIELD`.
3. Read `package.json` for `react-native` and `expo` versions.
4. Read `app.json` / `app.config.ts` for project name and bundle ID.

---

## Step 2 — Load skills

1. `react-native-docs/SKILL.md` is already loaded.
2. Load: `react-native-standards/SKILL.md`
3. Read: `react-native-standards/references/stack-radar.md`
4. Follow **Working standard**. Read whichever exist of `{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md`. Name missing app files in one line and continue. This command may write the files that are absent. Do not treat a missing file as a reason to stop. Unit `FEATURE.md` and `MEMORIES.md` are read at the end of Step 3, after the unit path is known.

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

3. `unit_docs_dir` = `{docs_dir}/units/{unit_path}`
4. `unit_type` = `feature_module` IF a path segment is `features` AND `basename` is not `features`; ELSE `layer_directory` (shared capability folder).
5. `file_list` = null (analyzer walks `unit_path` in the app repo).

### 3b — Flow slug (not a directory)

IF `scope_arg` is **not** an existing directory:

1. Sanitize to a slug: lowercase, spaces to hyphens. Call it `slug`.
2. Derive name variants: `pascal` (e.g. `orders` → `Order`, `order-detail` → `OrderDetail`), `hook` = `use` + `pascal`.
3. Build `file_list` by glob inside the app repo, excluding `node_modules`, `.expo`, `android`, `ios`:
   - `**/{pascal}*`
   - `**/{hook}*`
   - `**/{slug}*`
   Deduplicate. Keep source files (`.ts`, `.tsx`, `.js`, `.jsx`).
4. IF `file_list` is empty → STOP: "No files matched slug `{slug}`. Pass an existing directory or a slug that matches screens, hooks, or API files."
5. IF `file_list` has more than 80 files → STOP: "Slug `{slug}` matched {n} files — too broad for feature scale. Pass a directory instead."
6. `unit_docs_dir` = `{docs_dir}/flows/{slug}`
7. `unit_path` = `project_root` (constrained by `file_list`)
8. `unit_type` = `route_group`

### 3c — Unit doc paths

- `unit_feature_md` = `{unit_docs_dir}/FEATURE.md`
- `unit_memories_md` = `{unit_docs_dir}/MEMORIES.md`

IF `{docs_dir}/PRODUCT.md` does not exist: continue, but warn: "App docs are missing (`{docs_dir}/PRODUCT.md`). Writing unit FEATURE.md only. Run `/rn-docs` without `--scope` for the app map." Do **not** silently run a full app `/rn-docs`.

Read `unit_feature_md` and `unit_memories_md` when those files exist. They are the standard for this unit. A missing unit file does not stop this command.

---

## Step 4 — Discovery scan

Scan for existing documentation (see `react-native-docs/SKILL.md` discovery scan section), including `{docs_dir}` when it exists.

IF `scoped = true`, also scan `unit_docs_dir` and existing `{docs_dir}/**/FEATURE.md`.

For each hit, classify as `ADOPT`, `EXTEND`, `CONFLICT`, or `MIGRATE`.

IF `CONFLICT` found → surface to user. Ask which source takes precedence before continuing.

IF `MIGRATE` found → offer to copy those files into `{docs_dir}`. Ask before deleting them from the app repo.

IF `scoped = false` AND legacy filenames exist in the app (`docs/BUSINESS_FLOWS.md`, `docs/ARCHITECTURE.md`, `docs/STANDARDS.md`, `docs/STACK.md`) → treat them as sources to fold into PRODUCT / STRUCTURE / TECH under `{docs_dir}`. Show diffs. Ask before deleting the old files from the app.

Skip legacy folding when `scoped = true`.

Output a brief discovery summary:
```
Discovery:
  ADOPT:   [list of files]
  EXTEND:  [list of files]
  MIGRATE: [list of agent docs still inside the app]
  MISSING: [list of required doc files not found in {docs_dir}]
  CONFLICT: [list of disagreements — user must resolve]
```

---

## Step 5 — Brownfield analysis or greenfield interview

### Brownfield

Dispatch `agents/rn-codebase-analyzer.md`. One agent per route group or module when `scoped = false`. One agent when `scoped = true`. On Antigravity, pass the `Model` that the description of `rn-codebase-analyzer` names, and omit it if there is none or it is not among the choices of `invoke_subagent`. Pass absolute paths:

- `stack_radar_path`
- `product_path` (`{docs_dir}/PRODUCT.md` if it exists, else null)
- `structure_path` (`{docs_dir}/STRUCTURE.md` if it exists, else null)
- `tech_path` (`{docs_dir}/TECH.md` if it exists, else null)
- `tech_debt_path` (`{docs_dir}/TECH_DEBT.md` if it exists, else null)
- `feature_path`: this unit's `FEATURE.md` if it exists, else null. Scoped runs use `unit_feature_md`. Unscoped runs use `{docs_dir}/units/{unit_path}/FEATURE.md`.
- `memories_path`: existing files among `{docs_dir}/MEMORIES.md` and this unit's `MEMORIES.md` (`unit_memories_md` when scoped; `{docs_dir}/units/{unit_path}/MEMORIES.md` when not); or null if neither exists

The analyzer reads the app repo and those docs. It does not write. Do not pass unrelated unit files.

### Greenfield

Ask: "Describe the app's domain, primary users, and the main user journeys (3–5 sentences is enough)."

Use the answer to populate the required app templates when not scoped, or `FEATURE.md` when scoped. Do not create FEATURE.md files on a full run.

---

## Step 6 — Prepare the write, then author

Before the first write, when `docs_dir_override` is null:

1. Run the script with `--write`.
2. IF `state=no-repo`: ask, then `--init` as the skill describes, then `--write` again.
3. `{docs_dir}` is the `docs_dir` from `--write` (`reading_from` must equal `project_branch`). Rebase `unit_docs_dir` onto this path if Step 3 ran against the default branch's worktree.

When `docs_dir_override` is set, create that directory if needed. Do not run `--init`.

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
  - For each flow in the unit YAML: set Status to `documented-at {path}` where `{path}` is `unit_feature_md` relative to `{docs_dir}` (add a row if the flow is missing).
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

Before writing a flow block: scan `{docs_dir}/**/FEATURE.md`. IF a FEATURE.md already covers that flow → set index status to `documented-at <path>` (`<path>` relative to `{docs_dir}`) and **do not** write a PRODUCT flow block for it.

IF `expand_flow` is set:
  - IF that flow is `documented-at <path>` → STOP and tell the user to run `/rn-docs --scope` on that unit instead of expanding into PRODUCT.md.
  - ELSE write a full block for that flow even if it is `indexed-only`.

Never auto-create FEATURE.md files in full-project mode.

**STRUCTURE.md** — merge module shape YAML from all analyzers into the template. Fill: layout style, directory map, layer/feature boundaries, dependency rules, navigation topology, state ownership, data flow. Do not duplicate PRODUCT domain text.

**TECH.md** — write project-rule **overrides only** (not a copy of `react-native-standards`). If none, keep `None — skill defaults apply.` Populate the Stack section from `package.json` versions + stack-radar diff. Mark each dependency's radar status. (The Stack section is also regenerated by `/rn-radar`.)

**TECH_DEBT.md** — IF analyzer YAML has any `tech_debt` items: create from template if missing, then merge. Assign IDs (`TD-0001`, …) per this file on this branch. Sort by priority descending. IF no items → do not create the file.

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

## Step 7 — Summary and commit

Print:
```
/rn-docs complete

Mode: {full | scoped (--scope {scope_arg} → {unit_docs_dir})}
Docs: {docs_dir}  (branch {project_branch})

Files written:
  {list of created/updated files with change type: created | updated | skipped}

Pending confirmations:
  {list of proposed memory entries not yet confirmed}
  {list of file diffs awaiting approval}

Next steps:
  - Review written files and adjust anything machine-generated that does not match your intent.
  - Confirm or reject proposed memories above.
  - {IF scoped: Run /rn-docs without --scope if the app map is still missing.}
  - {IF full: Run /rn-docs --scope <feature> to document a unit.}
  - Run /rn-radar to refresh the Stack section in TECH.md.
```

Then follow **After writing** in `react-native-docs/SKILL.md`: commit and push `{docs_dir}`. Do not ask again. Skip that when `docs_dir_override` points inside the app repo; those files belong to the app's own commits.

---

## Merge

`merge_branch` is the docs branch to merge into the current project branch's docs.

1. Run the script with `--read`, then `--write`, so the target worktree exists. Handle `unconfigured`, `missing`, `detached`, and `no-repo` as in Step 0 and the skill. Do not `--init` during a merge unless he agrees the repo should exist first.
2. Follow **Merge** in `react-native-docs/SKILL.md` for `<branch> = merge_branch`.
3. Do not dispatch analyzers. Do not regenerate PRODUCT, STRUCTURE, or TECH except to renumber `TD-` references after `--check-ids`.

---

## Flags

| Flag | Description |
|------|-------------|
| `--greenfield` | Skip brownfield analysis; gather requirements interactively |
| `--brownfield` | Force brownfield mode even for a fresh checkout |
| `--docs-dir <path>` | Bypass `<docs-root>` for this run and use this directory as `{docs_dir}` |
| `--expand <flow>` | Write a full block for a flow currently listed as `indexed-only` (FEATURE.md when scoped; PRODUCT.md otherwise, unless `documented-at`) |
| `--scope <path-or-slug>` | Feature-scale docs. Existing dir → `{docs_dir}/units/<dir>/FEATURE.md`. Slug → `{docs_dir}/flows/<slug>/FEATURE.md`. Refuses bare top-level layers |
| `--merge <branch>` | Merge that docs branch into the current one |

---

## Boundaries

- Never overwrite `human-owned` files without showing a diff and getting approval.
- Never mark an inferred memory as `confirmed` without user approval.
- Never fabricate business rules, file paths, or citations. If uncertain, use `[inferred]` or add to open questions.
- Never author an empty `MEMORIES.md` or `TECH_DEBT.md`.
- Never write agent docs into the app repo unless `--docs-dir` explicitly points there.
- Never `git fetch` or `git switch` in the docs repo. Push only from **After writing**, with `git push origin <branch>` and no `-u`.
- Dispatch analyzers in parallel when `scoped = false`; do not process modules serially.
- Never regenerate app `STRUCTURE.md` or `TECH.md` in scoped mode.
- Never auto-write all FEATURE.md files during a full `/rn-docs`.
- Never document a top-level layer (`screens/`, `hooks/`, `components/`, `lib/`, …) as a feature.
- Never duplicate a FEATURE.md flow block into PRODUCT.md. Index with `documented-at <path>` instead.

$ARGUMENTS
