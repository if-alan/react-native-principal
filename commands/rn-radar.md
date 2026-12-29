---
name: rn-radar
description: Research and update the stack radar for React Native / Expo. Dispatches rn-radar-researcher agents in parallel for each topic area, collects findings, and asks for approval before rewriting any radar entry. Never auto-adopts changes.
category: workflow
usage: /rn-radar [--topic <topic>] [--all] [--model <haiku|sonnet|opus>]
personas: [principal-rn-engineer]
---

# /rn-radar

Keeps the stack radar current. Runs research in parallel, then asks for your approval before changing any entry. Nothing is auto-adopted.

---

## Parse input

`$ARGUMENTS`:
- `topic_filter` = value of `--topic` OR null
- `force_all` = true IF `--all` is present, ELSE false
- `researcher_model` = value of `--model` OR null. The value is `haiku`, `sonnet`, or `opus`; on Antigravity, a quoted Gemini name from `agy models` (`"Gemini Neon (High)"`) is also valid.
  - Value missing, or any other word: ASK which model to use, wait, and use the answer. Never guess.

IF `researcher_model` is set: say it in one line, for example `Model requested: researcher haiku.`

TOPICS (default: all):
`framework`, `navigation`, `state`, `storage`, `animation`, `styling`, `testing`, `build`, `native-modules`, `linting`

IF `topic_filter` is set → research only that topic.
IF `force_all` OR `topic_filter` is null → research all topics in parallel.

---

## Step 1 — Load radar

Read `react-native-standards/references/stack-radar.md`.

Extract:
- `last_reviewed` from frontmatter
- `review_interval_days` from frontmatter
- Current content per topic section

If this command is running inside a React Native project, resolve `{docs_dir}` with `react-native-docs/scripts/rn-docs-dir.sh --read` (Docs location and Working standard in `react-native-docs/SKILL.md`). On `unconfigured`, `missing`, or `detached`, say why and continue. Do not block research and do not offer to create the standard set. When `{docs_dir}` is set, read whichever of `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md` exist. Name missing ones in one line. Do not pass this tree to researchers.

---

## Step 2 — Check staleness

Calculate days since `last_reviewed`. IF `force_all = false` AND days < `review_interval_days`:
  PRINT: "Radar last reviewed {N} days ago ({last_reviewed}). Next review due in {M} days."
  ASK: "Run radar research anyway? (yes / no)"
  IF no → STOP.

---

## Step 3 — Dispatch researchers in parallel

Dispatch `agents/rn-radar-researcher.md` for each topic — **all at once in a single parallel wave**.

IF `researcher_model` is set, pass it as the per-call model (not as an input field) on every researcher start, including a replacement. IF null, pass no model, so the installed researcher's model applies (Claude Code: `opus`); on Antigravity, pass the `Model` that the researcher's description names, and omit it if there is none or it is not among the choices of `invoke_subagent`. If the harness cannot choose a model per sub-agent, or the research runs inline, say once that the flag is ignored, and continue.

Each agent receives:
```
topic:              {topic name}
current_entry:      {the current radar section for this topic}
current_rn_version: {from frontmatter}
current_expo_sdk:   {from frontmatter}
last_reviewed:      {from frontmatter}
```

Wait for all agents to return.

---

## Step 4 — Consolidate findings

Merge all researcher findings. Build a consolidated change list:

```
Radar research complete — {DATE}

Proposed changes (require your approval):

1. {topic}: {library/pattern} — {change type} — {brief explanation}
   Source: {url}
   Confidence: {high|medium|low}

2. ...

No-change items (confirmed current):
  {list}

Low-confidence findings (needs more evidence before adding to radar):
  {list}
```

IF there are no proposed changes → PRINT: "Radar is current. No changes proposed." and STOP.

---

## Step 5 — Review gate (AskUserQuestion per change)

For each proposed change, ask the user individually. Set `Project docs` from the `TECH.md` project rules read in Step 1. The Stack section is inventory, not a project rule. `no conflict` when those rules do not contradict the change. `docs not present` when `TECH.md` was not read.

```
Proposed radar update #{N}:
  Topic: {topic}
  Change: {description}
  Evidence: {source}
  Confidence: {level}

Project docs: {contradicts a TECH.md project rule | no conflict | docs not present}
Apply this change? (yes / no / defer)
```

- `yes` → mark for write
- `no` → discard
- `defer` → add to a deferred list; write to radar as a `review: deferred` note only

Do NOT batch questions — ask one at a time.

---

## Step 6 — Write approved changes

For each approved change:

1. Update the relevant section of `react-native-standards/references/stack-radar.md`.
2. Update the frontmatter `last_reviewed` date and `rn_version` / `expo_sdk` if changed.
3. Move any item promoted to "frozen" into the Frozen/Deprecated table.
4. If this command is running inside a React Native project, the app docs were read in Step 1. Resolve `{docs_dir}` again with `react-native-docs/scripts/rn-docs-dir.sh --read` (Docs location and Working standard in `react-native-docs/SKILL.md`) before a write. On `unconfigured`, `missing`, or `detached`, skip the project file and say why. If `{docs_dir}/TECH.md` exists and a version in its Stack section (`<!-- BEGIN STACK` … `<!-- END STACK -->`) is now out of date, run the script with `--write` first when `state` is not `ready`, then replace that section only. Do not rewrite Project rules. Bump `last-updated` in the TECH.md frontmatter. If `TECH.md` is missing, skip — `/rn-docs` owns creating it. Do not create a docs repo from `/rn-radar`.

---

## Step 7 — Summary

```
Radar updated — {DATE}

Applied:  {N} changes
Deferred: {N} changes
Rejected: {N} changes
Model:    {researcher_model} requested, not verified | --model ignored   (with --model)

Updated files:
  react-native-standards/references/stack-radar.md
  {docs_dir}/TECH.md Stack section if updated

New frozen/deprecated items:
  {list — these will be flagged by /rn-implement in future sessions}

Next steps:
  - Run /rn-implement on any code that uses a newly deprecated or frozen item.   (if any new frozen/deprecated items)
  - Review the Deferred changes and decide when to apply them.   (if Deferred > 0)
  - Commit stack-radar.md in the toolkit repo.   (if Applied > 0)
```

Show only the lines that apply. If nothing was applied and nothing was deferred, print `Next steps: none.`

---

## Flags

| Flag | Description |
|------|-------------|
| `--topic <name>` | Research only one topic area |
| `--all` | Force research even if within review interval |
| `--model <haiku\|sonnet\|opus>` | Model of the researcher sub-agents. On Antigravity, also a quoted Gemini name. Default: the installed agent's model (Claude Code: `opus`) |

---

## Boundaries

- Never auto-adopt a change. Every proposed update requires explicit approval.
- Never reduce the confidence level of a finding to make it easier to adopt.
- If a researcher returns a `low` confidence finding, surface it as low — do not promote it.
- The Frozen/Deprecated table is append-only during this command. Removing a frozen item requires explicit user instruction.
- After editing `{docs_dir}/TECH.md`, follow **After writing** in `react-native-docs/SKILL.md`: commit and push that worktree. Do not ask again. The stack-radar file itself stays in this toolkit repo, not in the docs repo. Do not commit or push `stack-radar.md` from this step.

$ARGUMENTS
