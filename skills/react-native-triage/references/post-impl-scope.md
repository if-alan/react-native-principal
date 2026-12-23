# Post-impl scope

`/rn-implement --post-impl` uses this in place of its Step 2. There is no triage report, so `SCOPE_IN` comes from git. Do not ask for confirmation; show the result and continue.

1. Choose the base, in this order:
   - `base_ref` is set → use it.
   - Current branch is a main branch (`develop`, `development`, `main`, `master`, or the branch `origin/HEAD` points to) → `HEAD`. Uncommitted changes and new files are the scope.
   - Otherwise → nearest candidate. For each of `develop`, `development`, `main`, `master`, the same names under `origin/`, and the `origin/HEAD` target, that exists locally: `ahead` = `git rev-list --count <merge-base(HEAD, candidate)>..HEAD`. Pick the smallest `ahead`. On a tie with different merge-bases, prefer the `origin/HEAD` target, then the order above.
   - No candidate exists → STOP. Say: "No base branch found. Re-run with `--base <ref>`."
2. Check that `git rev-parse --verify -q HEAD` succeeds. If it fails (no commits yet) → STOP. Say: "No commits yet, so there is no base to diff. Make a first commit, then re-run." Then run, with `<paths>` from **Change paths** in `/rn-implement` Step 1:
   ```bash
   BASE=$(git merge-base HEAD <base>) || exit 1; echo "$BASE"                                         # note the full SHA
   { git -c core.quotepath=false diff --name-only --relative --no-renames --diff-filter=d "$BASE" -- <paths>
     git -c core.quotepath=false ls-files --others --exclude-standard -- <paths>; } | sort -u          # SCOPE_IN
   git -c core.quotepath=false diff --name-only --relative --no-renames --diff-filter=D "$BASE" -- <paths>   # deleted_in_scope
   ```
   IF `git merge-base` fails (for example a wrong `--base`) → STOP. Say: "Base `<ref>` not found. Re-run with `--base <ref>`." Do not list untracked files.
   Shell variables do not persist between calls, so later steps use the literal SHA printed here. A rename shows as a deleted old path plus a new path. Deleted files stay out of `SCOPE_IN`, because the critic reads `SCOPE_IN` from disk.
3. IF `SCOPE_IN` and `deleted_in_scope` are both empty → STOP. Say: "No changes to review. For the last commit, re-run with `--base HEAD~1`." Do not call the critic.
4. Show one line, then continue without waiting: `Scope from git (base: <ref> @ <sha7>, <N> commits ahead, <main|feature> branch <name>): <files>. Deleted: <files or none>. Change with --base <ref>.`
5. Write the derived scope: `SCOPE_IN` marked `derived from git`, `SCOPE_OUT` and `DEFERRED` empty, and `Blast radius: not mapped (post-impl)`.
6. Load the unit and flow docs that apply, by `unit-docs.md` (same folder as this file), with the `SCOPE_IN` paths as the blast radius. They fill `feature_path` and `memories_path` for the critic.
7. In `/rn-implement` Step 4, pass:
   - `triage_report`: the derived scope from step 5.
   - `deleted_in_scope`: the deleted list from step 2.
   - `diff_or_files`: `git -c core.quotepath=false diff --relative --no-renames <base-sha> -- <paths> <content excludes>`, with the literal SHA from step 2, then the full content of each file from the `git ls-files` output of step 2, marked `new`. The rule there for lockfiles, binary files, and `.env*` applies.

   In the critic summary, say that Check S compared the diff with a scope derived from that same diff, so it does not prove the scope is right. On a branch that was stacked on another feature branch, the nearest-candidate base may include that branch's commits; the `N commits ahead` figure shows this.
8. If the user fixes findings and re-runs the critic, always re-derive the scope from git before that critic call, so new files created by the fix are reviewed.
