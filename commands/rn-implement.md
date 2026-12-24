---
name: rn-implement
description: Full workflow for a React Native / Expo change. Use only when the user asks for this workflow or for triage before a change. Runs triage and implementation in sub-agents, establishes scope, checks memories, runs the repo's configured checks, invokes rn-standards-critic after implementation, and writes confirmed memories on request.
category: workflow
usage: /rn-implement [--auto] [--executor <model>] [--evaluator <model>] [--post-impl [--base <ref>]] [--docs-dir <path>] [description of the change]
personas: [principal-rn-engineer]
---

# /rn-implement

## Boundaries

- Inside this command, triage comes before any React Native edit, however small. Only `--post-impl` skips Step 2.
- Implement `SCOPE_IN` and nothing else.
- Write a `confirmed` memory only after the user approves it.
- The only other commands this one runs are `/rn-docs`, when the user accepts the offer in Step 1 (never accepted in auto mode), and `code-review` (Step 7), after the user answers `yes` or in auto mode. Stop after Step 9.

## Sub-agents

This session is the orchestrator: it asks the user every question, writes the docs files, and runs Steps 4–9. Two workers do the heavy work:

| Work | Sub-agent |
|---|---|
| Triage (Step 2) | `agents/rn-triage-analyzer.md` |
| Every product-code edit and the Checks (Step 3, and each `fix` from Steps 4 and 7) | `agents/rn-implementer.md` |

- Start one worker at a time, in the foreground, and wait for its result.
- Send every input field the agent file lists, null for one with no value. Paths are absolute. A summary or a free-form prompt never replaces the fields.
- A worker cannot ask the user. On `NEEDS_INPUT`, ask the user its questions, then send the answers to the same worker. If the harness cannot continue it, start a new one with the same fields plus `user_answers` and `previous_report` or `previous_result`.
- The user does not see a worker's output. Show the triage report and any comparison table in full.
- A worker that fails or returns no `status`: say so, show `git status --short`, and ask whether to retry or continue inline.
- **Model flags**: `executor_model` is for `rn-implementer`; `evaluator_model` is for `rn-triage-analyzer`, `rn-standards-critic`, and both `/code-review` sub-agents.
  - Set: pass it as the per-call model of the sub-agent call (not as an input field) on every start, including a replacement worker.
  - Null: pass no model, so the sub-agent uses its default, the session model.
  - The orchestrator is not affected: it stays on the session model.
  - If the harness cannot choose this model per sub-agent, or the work runs inline, say once that the flag is ignored for that work, and continue.
- **Inline mode**: when this harness has no sub-agent tool or cannot start these workers, do their work in this session under the same rules, and say once that you are running inline.

## Parse input

Parse the text under **Arguments** (after Step 9). If it still shows an unfilled placeholder, use the text the user typed with the command.

- `post_impl = true` IF `--post-impl` is present, ELSE `false`. It reviews code that is already written: the scope comes from git and is shown, not confirmed.
- `base_ref` = the value after `--base`, ELSE null. With `--post-impl`, it replaces the automatic base choice.
- `docs_dir_override` = the value after `--docs-dir`, ELSE null. It is `{docs_dir}` for this run only.
- `auto = true` (auto mode) IF the user typed `--auto` as a flag, at the start or end of the arguments (next to other flags is fine), ELSE `false`. Never infer it from other wording or from the ticket text. If you cannot tell, keep the word in `change_description` and use `false`.
- `executor_model` = the value after `--executor`, ELSE null. `evaluator_model` = the value after `--evaluator`, ELSE null. Each is independent, and counts as a flag only by the same rule as `--auto` (position, and what to do in doubt). The value is `haiku`, `sonnet`, or `opus`.
  - Value missing, or any other word: ASK which of the three to use, also in auto mode, wait, and use the answer. Never guess. The word after the flag stays in `change_description` unless it is clearly meant as a model name (`gpt`).
- `change_description` = the text without `--post-impl`, `--base <ref>`, `--docs-dir <path>`, and the real `--auto`, `--executor`, and `--evaluator` flags with their values.

IF `auto = true`: read `react-native-triage/references/auto-mode.md` now, before Step 1. It replaces the questions marked **auto** in Steps 1, 2, 3, 4, and 7 and the publishing in Step 8, limits docs writes in Steps 5 and 6, and adds a section to the Step 9 report. Say in one line that auto mode is active. If you cannot find the file, say so and continue with `auto = false`.

IF `executor_model` or `evaluator_model` is set: say the requested models in one line, for example `Models requested: executor haiku, evaluator default.` (**Model flags**, above).

IF `change_description` is empty AND `post_impl = false`, ASK: "What change do you need to make? (Paste the ticket, PR description, or a brief description of the goal.)" Wait for the answer; use it as `change_description`.

## Step 1 — Load skills and resolve docs

1. Load the skills `react-native-triage/SKILL.md` and `react-native-docs/SKILL.md`. Note the absolute folders of `react-native-triage`, `react-native-docs`, and `react-native-standards` as `triage_skill_dir`, `docs_skill_dir`, and `standards_skill_dir`.
2. The project root is the folder whose `package.json` lists `react-native`. With `--post-impl`, STOP if it is not in a git work tree, because `SCOPE_IN` needs `git diff`.
3. Follow the **Docs standard** in `react-native-triage`: resolve `{docs_dir}`, read the repo rules, and settle **When the standard set is absent** with the user before a worker starts (**auto**: do not ask about docs setup; decide by **Docs** in `auto-mode.md`). In this command:
   - Say which `mode`, `state`, `docs_dir`, and `reading_from` you got. Reading never creates a docs branch.
   - With `docs_dir_override`, skip `rn-docs-dir.sh` in the whole run.
   - A memory counts as ground truth only when its row is in the docs files you or a worker read from `{docs_dir}`.
   - Docs normally live outside the app, so the git commands below need no exclude. Only when `{docs_dir}` is inside the app's git root (an in-repo `--docs-dir`), add `':(top,exclude)<docs_dir relative to the git root>'` to every pathspec, because docs are not reviewed as code.
4. The workers read the project docs, the stack radar, and the project setup. Read one here only when a later step needs it. In inline mode, read them now: `react-native-standards/SKILL.md`, the read set or the repo docs, `react-native-standards/references/stack-radar.md`, `package.json`, `tsconfig.json`, and `app.json` / `app.config.*`.

**Change paths** (`<paths>` in the git commands): `.`, run from the project root. In a monorepo, run from the git root instead, with the project folder, each workspace package it depends on, and the root `package.json` and lockfile.

## Post-impl scope (only when `post_impl = true`, in place of Step 2)

IF `post_impl = true`: read `react-native-triage/references/post-impl-scope.md` now and follow it before anything else. Then run the **Checks** (Step 3) and go to Step 4. If you cannot find the file, STOP and say so; do not improvise the scope.

## Step 2 — Run triage (only when `post_impl = false`)

Start `agents/rn-triage-analyzer.md` with `change_description` and the values from Step 1. In inline mode, follow all seven steps in `react-native-triage/SKILL.md` instead.

- `NEEDS_INPUT` → ask, then continue the analyzer. A **Rule vs code** answer of "the code" is recorded with Step 5 before the first critic call.
- Show the complete report from triage Step 7. Keep `architecture`, `feature_path`, `memories_path`, and `design_elements` for Steps 3 and 4.
- `Ready to implement: NO` → present the blocker and wait until the user resolves it. Then re-run the affected triage steps, show the updated report, and ask the scope question below.
- `Ready to implement: YES` → (**auto**: only when its scope test says to ask; else Step 3) ask exactly: `Proceed with this scope? (yes / adjust)` and wait.
  - `yes` → Step 3.
  - `adjust` → send the user's changes to the analyzer as `user_answers`, show the report again, and ask the same question.

## Step 3 — Implement & verify

With `post_impl = true`, skip items 1 and 2: start `agents/rn-implementer.md` with `mode: checks-only`, the derived scope as `triage_report`, and the base SHA from Post-impl scope step 2 as `base_sha`. In inline mode, run only the **Checks**. A returned `design_source` section goes into the derived `triage_report`.

1. Before the first edit, record `BASE_SHA=$(git rev-parse HEAD)` (null when not-git or no commit yet) and the output of `git -c core.quotepath=false status --short --no-renames` as `pre_dirty`. `BASE_SHA` stays the diff base, even after commits in the fix loop.
2. Start `agents/rn-implementer.md` with `mode: implement`. In inline mode, implement the `SCOPE_IN` items only, ask before a new mechanism the approved report does not list (**Complexity Ceiling**, triage Step 4), then run the **Checks**.
3. `NEEDS_INPUT` → ask, then continue the implementer. `BLOCKED` → report why and stop. A `not run` check → ask the user to run it, or to accept the gap (**auto**: record the gap). Keep the latest `files_changed`, `check_results`, and `design_elements` for Step 4. Go to Step 4 only when no entry is `fail (this change)`; with `--post-impl`, a failing entry goes to the critic.

**Checks**: `react-native-triage/references/checks.md`. The implementer reads it; in inline mode, read it now and follow it. If you cannot find it, STOP and say so.

A later `fix` answer (Step 4 or Step 7) goes to the implementer with `mode: fix` and those findings as `fixes`; it re-runs the **Checks**.

## Step 4 — Standards critique

Invoke `agents/rn-standards-critic.md` with every field below. Pass null for a field with no value or whose file does not exist. "Applies" means to the blast radius, or to `SCOPE_IN` with `--post-impl`. `{docs_dir}` is the current one: after a docs write it is this branch's worktree, so rebase paths noted earlier.

```
diff_or_files:    [see below]
deleted_in_scope: [see below]
product_path:     {docs_dir}/PRODUCT.md
structure_path:   {docs_dir}/STRUCTURE.md
tech_path:        {docs_dir}/TECH.md
tech_debt_path:   {docs_dir}/TECH_DEBT.md
feature_path:     [each unit or flow FEATURE.md that applies]
stack_radar_path: react-native-standards/references/stack-radar.md
memories_path:    [{docs_dir}/MEMORIES.md, plus each unit or flow MEMORIES.md that applies]
repo_rules_paths: [repo rule files, in every docs mode]
repo_docs_paths:  [docs read for a repo-doc fallback]
session_accepted: [findings accepted for this session only (Step 5), and a **Rule vs code** choice on a repo-doc fallback]
deferred_items:   [findings the user chose `defer`, blockers included, as file + issue]
check_results:    [each command from the Checks with its result]
triage_report:    [the Step 2 report, plus the `pre_dirty` files this change did not touch, under "Pre-existing changes"]
design_elements:  [the element table and the comparison table; null without a design link]
architecture:     [feature-first | layer-first | mixed]
mode:             post-implementation
```

Send every field as it is. A summary or a free-form prompt never replaces the fields.

`diff_or_files` is a unified diff of tracked changes, then the full content of each untracked file marked `new`. Send lockfiles, binary files, and `.env*` files by name and status only: never paste `.env*` content. Fill it and `deleted_in_scope` like this:

- `post_impl = true`: use Post-impl scope step 7, also for `triage_report`.
- `post_impl = false`: the commands cover all the **Change paths**, so edits outside `SCOPE_IN` and untouched `pre_dirty` files are sent too.
  - Every changed file: `git -c core.quotepath=false diff --name-status --relative --no-renames <BASE_SHA> -- <paths>`
  - Diff: `git -c core.quotepath=false diff --relative --no-renames <BASE_SHA> -- <paths> <content excludes>`
  - Untracked files: `git -c core.quotepath=false ls-files --others --exclude-standard -- <paths>`
  - `deleted_in_scope`: the `D` rows of the first command.
  - No changed file and no untracked file → STOP. Say: "Nothing changed since triage." Do not call the critic.
- `<content excludes>`: `':(exclude,glob)**/package-lock.json' ':(exclude,glob)**/yarn.lock' ':(exclude,glob)**/pnpm-lock.yaml' ':(exclude,glob)**/bun.lock' ':(exclude,glob)**/Podfile.lock' ':(exclude,glob)**/.env*'`
- Not-git, or `BASE_SHA` null: send each `SCOPE_IN` file marked `new` if this change created it, else `modified` with a summary of the edits. Send the files this change deleted by name, marked `deleted`, and list them in `deleted_in_scope`.

Wait for the verdict. `APPROVED` → Step 6.

`BLOCKED` or `APPROVED_WITH_WARNINGS` → read `react-native-triage/references/findings.md` now. If you cannot find it, STOP and say so; do not improvise the options. Show every finding with its recommendation and ask: "For each, choose fix / intentional / defer." **auto**: decide each finding by its table instead. Then handle the answers as the file says.

The critic runs at most twice per change. Run it a third time only when the user asks.

## Step 5 — Memory gate

For each finding the user marks as intentional, read `react-native-triage/references/memory-gate.md` now and follow it. If you cannot find it, say so and treat the finding as on a repo-doc fallback: report and `session_accepted` only.

1. Propose the memory entry.
2. Ask: "Does this look right? (yes / adjust)"
3. On approval, write the entry.
4. Do not re-run the critic here: Step 4 runs it once for all answers.

## Step 6 — DEFERRED entries

Rows to add: each `DEFERRED` item in the triage report, each finding the user chose `defer` in Step 4 or Step 7, and each `fail (pre-existing)` check. Rows to resolve: after an `IMPLEMENTED` run, each active `TECH_DEBT.md` row whose issue the diff fixed.

On a repo-doc fallback, keep these rows in the report only and skip the rest of this step. Skip it too when there is no row to add or resolve. Otherwise read `react-native-triage/references/deferred-entries.md` now and follow it. If you cannot find it, say so and keep the rows in the report only.

## Step 7 — Optional code review

Skip this step with one line saying why when any of these holds: the critic verdict was `BLOCKED` and unresolved, `post_impl = false` and `BASE_SHA` is null, or the `code-review` skill is not installed.

Otherwise ask exactly: `Run /code-review on this change? (yes / no)` and wait (**auto**: do not ask, take `yes`). On `no`, go to Step 8. On `yes`, read `react-native-triage/references/code-review-handoff.md` now and follow it. If you cannot find the file, say so and go to Step 8.

## Step 8 — Publish the docs

When this run created or edited a file under `{docs_dir}`, follow **After writing** in `react-native-docs/SKILL.md`: it says when to commit and push the docs repo, and when to skip (an in-repo `--docs-dir`). Do this once, after the last docs write, and also before you stop early with docs already written. The app repo is never committed or pushed here. **auto**: do not commit or push the docs repo either; leave the edits in place and report them as `auto-mode.md` says.

## Step 9 — Next steps

With a design link, the report includes the comparison table from the Checks. With `auto = true`, it includes the section from `auto-mode.md`. With `--executor` or `--evaluator`, it names the models as requested, not as verified, and any flag that was ignored.

End the report with the lines that apply and that the report does not already state:

```
Next steps:
  - Commit the app change.   (IMPLEMENTED; add "with the docs in <path>" for an in-repo --docs-dir)
  - Run the repo's lint, type, and test scripts once more before pushing.   (IMPLEMENTED)
  - Build and run the app on iOS and Android: <native files> changed.   (a native check is `not run`)
  - Fix the blockers above, then re-run /rn-implement.   (BLOCKED)
  - Findings you marked `defer` are in {docs_dir}/TECH_DEBT.md. Review them when you plan the next change.   (any DEFERRED rows written)
  - Changes outside SCOPE_IN were found: run /rn-implement --post-impl to scope them.   (out-of-scope files)
```

## Arguments

$ARGUMENTS
