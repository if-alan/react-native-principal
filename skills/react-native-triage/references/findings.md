# Findings

## What to fix now

For every finding from the critic or `/code-review`, recommend one answer; the user decides (in auto mode, the table in `auto-mode.md`, same folder as this file):

- `fix`: it can happen with the code that exists today, and either it is serious (a security hole, data loss, a crash, a failed acceptance criterion, a failing check) or the fix is a local edit inside `SCOPE_IN` that adds no new mechanism.
- `defer`: everything else. One `TECH_DEBT.md` row (`/rn-implement` Step 6), then move on.

A serious finding gets no `defer` option, with one exception: when its only fix needs a new mechanism, ask as in the **Complexity Ceiling** (`react-native-triage/SKILL.md` Step 4), and the user may let it wait. For a critic blocker, its `[serious]` tag and `fix needs:` decide whether `defer` is offered. A repo rule on this topic beats this section.

## Handle the answers to a critic verdict

`/rn-implement` Step 4, after the user answers or auto mode decides. Answers may be mixed; handle them in this order:

1. `intentional` → Step 5 for each item.
2. `defer` → add it to `deferred_items`. Step 6 writes its row.
3. `fix` → implement the fixes and re-run the **Checks** (Step 3). With `--post-impl`, then re-derive the scope (Post-impl scope step 8).
4. If any item was `fix` or `intentional`, run the critic once more with `session_accepted` and `deferred_items` filled. If all were `defer`, go to Step 6.

After the second verdict, handle the answers the same way without a third run: the Checks verify those fixes, and the report names the ones the critic has not seen.
