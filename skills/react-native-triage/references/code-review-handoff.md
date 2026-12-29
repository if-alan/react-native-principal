# Code review handoff

`/rn-implement` Step 7, after the user answers `yes`, or in auto mode. Load the `code-review` skill and follow it with:

- Fixed point: `BASE_SHA`, or with `--post-impl` the base SHA printed by Post-impl scope step 2. Do not ask the user for it.
- Spec source: `change_description` plus the scope statement and `SCOPE_IN` from the triage report. With `--post-impl`, only the ticket text, if the user named a ticket: the scope came from the same diff, so it is not a spec. Without a ticket, let the skill look for one or ask.
- In auto mode: answer the skill's own questions as in **Code review** in `auto-mode.md` (same folder as this file), without asking the user.
- Pre-existing changes: pass the `pre_dirty` list so the review names those files as pre-existing.
- Model: start both sub-agents (Standards and Spec) with `reviewer_model` as the per-call model. When it is null on Claude Code, use the `model:` of the installed critic, `~/.claude/agents/rn-standards-critic.md`; if that file or line is missing, use `opus`. When it is null on Cursor, use the `model:` of `~/.cursor/agents/rn-standards-critic.md`; if that file or line is missing, or the value is `inherit`, pass no model. When it is null on Antigravity, pass the `Model` that the description of `rn-standards-critic` names; if it names none, or it is not among the choices of `invoke_subagent`, omit `Model`. On other tools, pass no model.

The report is a list of leads. For each finding, recommend an answer (**What to fix now** in `findings.md`, same folder as this file) and ask `fix / intentional / defer`; in auto mode, decide by the **Findings** table in `auto-mode.md`. Handle the answers as in `/rn-implement` Step 4:

- `intentional` → Step 5.
- `defer` → add it to `deferred_items` and write its row (Step 6).
- `fix` → implement it inside `SCOPE_IN` and re-run the **Checks** (Step 3).

Do not re-run the critic or `code-review` afterwards. Continue with Step 8 (Acceptance criteria).
