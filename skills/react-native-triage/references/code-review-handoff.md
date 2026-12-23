# Code review handoff

`/rn-implement` Step 7, after the user answers `yes`. Load the `code-review` skill and follow it with:

- Fixed point: `BASE_SHA`, or with `--post-impl` the base SHA printed by Post-impl scope step 2. Do not ask the user for it.
- Spec source: `change_description` plus the scope statement and `SCOPE_IN` from the triage report. With `--post-impl`, none: the scope came from the same diff, so it is not a spec. Let the skill look for one or ask.
- Pre-existing changes: pass the `pre_dirty` list so the review names those files as pre-existing.

The report is a list of leads. For each finding, recommend an answer (**What to fix now** in `findings.md`, same folder as this file) and ask `fix / intentional / defer`. Handle the answers as in `/rn-implement` Step 4:

- `intentional` → Step 5.
- `defer` → add it to `deferred_items` and write its row (Step 6).
- `fix` → implement it inside `SCOPE_IN` and re-run the **Checks** (Step 3).

Do not re-run the critic or `code-review` afterwards. Continue with Step 8.
