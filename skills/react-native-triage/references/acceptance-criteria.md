# Acceptance criteria

`/rn-implement` Step 8. Use the criteria exactly as the ticket or `change_description` words them.

## 1. Give each criterion one status

Read the final code, after every fix of this run. A worker's or reviewer's claim is a lead, not evidence.

| Status | Evidence |
|---|---|
| `met` | `file:line` in the code, plus a passing check or test when one can prove the criterion |
| `unmet` | What is missing or wrong, in the code or its test |
| `manual` | The code is in place, but proof needs a device, a backend, a human eye, or a check that was `not run`. Say what to check |

- A failing or `not run` check never supports `met`, and neither does a criterion with an open finding against it. In doubt, it is not `met`.
- A native build (iOS) or native build (Android) that was `not run` means a criterion that needs that platform is `manual`, not `met`.
- A criterion that applies to both iOS and Android is `met` only with evidence for both platforms.
- Behaviour that can only be proven on a device is `manual`.
- A criterion the ticket gives to another ticket is `unmet`, stays open, and is not asked about. Name that ticket.

Show the table for every criterion: `Criterion | Status | Evidence`.

## 2. Unmet: ask, then one fix round

For each `unmet` criterion, recommend an answer with a one-line reason and ask `do now / leave open`, all in one message (in auto mode, decide as in **Acceptance criteria** in `auto-mode.md`, same folder as this file).

- `do now` inside `SCOPE_IN` → send all of them together to the implementer with `mode: fix`.
- `do now` that needs files outside `SCOPE_IN` or a new mechanism → first ask as in the **Escape hatch** or **Complexity Ceiling** (`react-native-triage/SKILL.md`). Add files the user approves to `SCOPE_IN`.
- `leave open` → no `TECH_DEBT.md` row: an unmet criterion is unfinished work, not tech debt.

After the fix, check again every criterion the fix could affect, `met` ones included, and show the updated table. There is one round: a criterion still `unmet` stays open. The critic and `code-review` do not run again, so the report names these fixes as not reviewed.

## 3. Manual: ask once

On the final code, list each `manual` criterion with what to check and ask `confirmed / leave open` (in auto mode, leave them open). Only the user's `confirmed` allows its tick.

## 4. Tick in the tracker

Tick the `met` criteria and the `manual` ones the user confirmed, without asking. Follow the tracker instructions found in `/rn-implement` Step 1.

1. Read the ticket again right before writing.
2. Change only `- [ ]` to `- [x]` on those lines. Skip a criterion whose text changed since it was checked, and say so.
3. Leave everything else as it is: the wording, the other boxes, and the ticket's status. If a box is already ticked but its criterion is not `met`, leave it ticked and say so in the report.

When the ticket cannot be written (no ticket ID, no tool, a failed write) or its criteria have no checkboxes, keep the table in the report and say that nothing was ticked.
