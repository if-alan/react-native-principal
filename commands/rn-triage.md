---
name: rn-triage
description: Mandatory pre-implementation gate for React Native changes. Runs triage, establishes scope, checks memories, optionally invokes rn-standards-critic after implementation, and writes confirmed memories on request.
category: workflow
usage: /rn-triage [--post-impl] [description of the change]
personas: [principal-rn-engineer]
---

# /rn-triage

Triage is mandatory before writing or modifying any React Native code. It is also available after implementation via `--post-impl` to get a standards critique before committing.

---

## Parse input

`$ARGUMENTS`:
- `post_impl = true` IF `--post-impl` flag is present, ELSE `false`
- `change_description` = `$ARGUMENTS` with `--post-impl` stripped

IF `change_description` is empty AND `post_impl = false`:
  ASK: "What change do you need to make? (Paste the ticket, PR description, or a brief description of the goal.)"
  Wait for answer; use it as `change_description`.

---

## Step 1 — Load skills and memories

1. Load skill: `react-native-standards/SKILL.md`
2. Load skill: `react-native-triage/SKILL.md`
3. Load skill: `react-native-docs/SKILL.md` (Docs location and Working standard).
4. Run `react-native-docs/scripts/rn-docs-dir.sh --project "<project-root>" --read`.
   - `detached`: STOP. Do not read or write agent docs.
   - `not-git`: continue only if this is a greenfield app that is not a git repo yet; otherwise STOP.
   - Otherwise `{docs_dir}` is the script's `docs_dir` (empty when `state=no-repo` or when `mode` is `unconfigured` or `missing`). `reading_from` may be the default branch when `state=new-branch`. Say so in one line. Do not create a branch during triage reads.
5. Follow **Working standard**, including **When the standard set is absent**. If the set exists, read whichever exist of `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md`. Name missing files in one line and continue. `confirmed` memories on this branch are ground truth. `TECH.md` project rules beat the skill; the Stack section is inventory. Do not contradict `PRODUCT.md`. Place new files per `STRUCTURE.md`. Do not implement a `TECH_DEBT.md` item the ticket does not name. If the set is absent and he declines, remember `repo_docs_paths` for the critic. Do not ask for a docs folder on that path.
6. Read `react-native-standards/references/stack-radar.md`.

Unit `FEATURE.md` and `MEMORIES.md` under `{docs_dir}/units/` and `{docs_dir}/flows/` are loaded during skill Step 3, once the blast radius is known — not here. A memory confirmed only on another docs branch is not ground truth until `/rn-docs --merge`.

---

## Step 2 — Run triage

Follow all seven steps in `react-native-triage/SKILL.md` using `change_description` as the input.

Output the complete triage report as specified in `react-native-triage/SKILL.md` Step 7.

IF `Ready to implement: NO` → present the blocker and wait. Do not proceed to Step 3 until the user resolves the blocker.

---

## Step 3 — Implement (if pre-impl mode)

IF `post_impl = false` AND `Ready to implement: YES`:
  Proceed with implementation of `SCOPE_IN` items only.
  After implementation is complete, go to Step 4.

IF `post_impl = true`:
  Skip to Step 4 immediately.

---

## Step 4 — Standards critique

Invoke `agents/rn-standards-critic.md` with:

```
diff_or_files:    [list of modified files]
product_path:     {docs_dir}/PRODUCT.md (if it exists, else null)
structure_path:   {docs_dir}/STRUCTURE.md (if it exists, else null)
tech_path:        {docs_dir}/TECH.md (if it exists, else null)
tech_debt_path:   {docs_dir}/TECH_DEBT.md (if it exists, else null)
feature_path:     [each unit FEATURE.md that applies to the blast radius, else null]
stack_radar_path: react-native-standards/references/stack-radar.md
memories_path:    [{docs_dir}/MEMORIES.md if it exists, plus each unit MEMORIES.md that applies to the blast radius]
repo_docs_paths:  [paths read for a repo-doc fallback, else null]
triage_report:    [the triage report from Step 2]
mode:             post-implementation
```

Wait for the agent to return a verdict.

IF verdict is `BLOCKED`:
  Show blockers. Ask: "Do you want to fix the blockers, or mark any as intentional?"
  IF user marks as intentional → go to Memory Gate (Step 5) for each marked item.
  IF user wants to fix → implement fixes, then re-run critic (loop back to Step 4).

IF verdict is `APPROVED_WITH_WARNINGS`:
  Show warnings. Ask: "Any of these intentional?"
  IF yes → go to Memory Gate (Step 5).
  ELSE → proceed to Step 6.

IF verdict is `APPROVED`:
  Proceed to Step 6.

---

## Step 5 — Memory gate

For each finding the user marks as intentional:

1. Propose the memory entry:
   ```
   Scope: {affected file glob or path}
   Type:  deliberate-deviation | business-rule | constraint | preference | gotcha
   Memory: {one-line description — max ~200 chars}
   Evidence: {file:line}
   ```
2. Ask: "Does this look right? (yes / adjust)"
3. On approval, if this session is a repo-doc fallback: keep the entry in the report only. Do not create `{docs_dir}`. Otherwise append as a `confirmed` entry with a new `M-NNN` id. Choose the file:
   - IF the entire SCOPE_IN sits under one `<p>` that already has `{docs_dir}/units/<p>/FEATURE.md` or `{docs_dir}/units/<p>/MEMORIES.md` → write `{docs_dir}/units/<p>/MEMORIES.md`. The same rule applies to a `flows/<slug>/` pair when every SCOPE_IN path matches that file's Scope globs.
   - ELSE → write `{docs_dir}/MEMORIES.md`.
   Before the first write, run `rn-docs-dir.sh --write` (and `--init` only after Abu Faruq agrees, per the docs skill) so `{docs_dir}` is this branch's worktree. IF the target file does not exist, create it from `react-native-docs/templates/MEMORIES.md` first. If the table still has the placeholder `—` row, replace it rather than appending beside it. Do not also write it into `TECH.md` — memories are the single store of intent. Number `M-NNN` per file, per branch (unit files have their own sequence).
4. Re-run critic to confirm the finding is now skipped. On a repo-doc fallback, do not re-run for that reason. Say that the finding is accepted for this session only, because no memory file was written.

---

## Step 6 — DEFERRED entries

For each `DEFERRED` item in the triage report, append to `{docs_dir}/TECH_DEBT.md`. On a repo-doc fallback, keep the rows in the report only and skip the rest of this step. Otherwise run `rn-docs-dir.sh --write` first (same `--init` rule as the Memory Gate) when `{docs_dir}` is not yet this branch's worktree:

```markdown
| TD-NNN | {DATE} | {file:line} | {issue} | {standard} | {priority} | open | — |
```

Assign priority based on the time-bomb guard:
- `high` → frozen/deprecated item
- `medium` → standards gap
- `low` → style or minor quality issue

IF `{docs_dir}/TECH_DEBT.md` does not exist, create it from the template at `react-native-docs/templates/TECH_DEBT.md`. If the table still has the placeholder `TD-0001` / `{{DATE}}` row, replace it rather than appending beside it. Number `TD-NNN` per this file on this branch.

## Step 7 — Commit offer

Follow **After writing** in `react-native-docs/SKILL.md` when this command created or edited a file under `{docs_dir}`. Commit and push. Do not ask again. On a repo-doc fallback this command wrote nothing, so skip this step.

---

## Flags

| Flag | Description |
|------|-------------|
| `--post-impl` | Skip to critique only; do not run pre-implementation triage |

---

## Boundaries

- Never implement anything outside `SCOPE_IN`.
- Never create a new `confirmed` memory without explicit user approval.
- Never skip the triage step even for "small" changes.
- Always exit cleanly after the final step — do not chain into other commands.

$ARGUMENTS
