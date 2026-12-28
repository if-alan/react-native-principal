# Auto mode

`/rn-implement --auto`, for this run only. The user reviews once, at the end, before committing. This file replaces only the questions and the docs publishing it names. Everything else works as without `--auto`, including every STOP (a detached HEAD too), and nothing is committed, pushed, or merged, in the app repo or the docs repo. Ticking acceptance criteria in the tracker (Step 8) is allowed.

A scope accepted here counts as approved, and a finding decided here counts as answered, wherever the workflow needs that. A new mechanism and a `confirmed` memory always need the user's own answer.

## Still ask

Ask these as without `--auto`, wait, then continue from that point in auto mode:

- a missing or unknown `--analyzer`, `--implementer`, or `--reviewer` value
- a typed `--executor`, `--evaluator`, or `--orchestrator` flag (**Parse input** in `/rn-implement`)
- a missing change description, and `Ready to implement: NO`
- a worker's `NEEDS_INPUT`, except the two below
- a worker that failed; also a critic or code review that failed or returned no result, which never counts as approved

Answer these two `NEEDS_INPUT` questions yourself and name them in the final report: a `not run` check (accept the gap) and an offer to set up project docs (no, as in **Docs** below).

## Docs (Steps 1, 5, 6, and 9)

- **Standard set absent, and the app has other docs**: do not make the offer. The answer is `no`: continue on the repo-doc fallback, and name it in the final report.
- **No docs folder (`unconfigured`, `missing`) or no docs repo (`state=no-repo`, `missing-default`)**: do not ask for a folder, and do not ask for or run `--init` or the installer. Continue with the standard that applies: the repo-doc fallback, or `react-native-standards` and the stack radar when the app has no other docs. Keep `DEFERRED` rows in the report only, and say why.
- **The docs repo exists, or `--docs-dir` is set** (then without the script): `--write` and the `TECH_DEBT.md` rows work as without `--auto`, except on a repo-doc fallback, which writes nothing.
- **Memory**: always ask for approval (Step 5). When the user approves one and there is no docs folder or repo, treat it as "the user declined the docs folder or repo" in `memory-gate.md` (same folder as this file): `session_accepted` and the report.
- **Publishing (Step 9)**: skip **After writing** in `react-native-docs/SKILL.md`, whatever `RN_DOCS_AUTO_PUBLISH` says. Leave the docs edits uncommitted in `{docs_dir}` and list them in the final report, also when the run stops early.

## Scope (Step 2)

Show the full triage report. Skip the scope question only when the report says `Ready to implement: YES` and has no open question, no `POSSIBLE_INTENTIONAL`, and nothing under `New mechanisms`. Otherwise ask it. Apply this test again to every updated report, also after `adjust`.

## Checks (Step 3, and after every fix)

- `not run`: record the gap and continue. It is never a pass. This includes `native build (iOS)` and `native build (Android)`: one gap for each platform that was not built and run.
- `fail (this change)`: as without `--auto`, fix it inside `SCOPE_IN` or ask. With `--post-impl` it goes to the critic. When no critic run follows, send it to the implementer as a `fix` once; if it still fails, ask.

## Findings (Steps 4 and 7)

Show every finding with its decision and a one-line reason, in place of the `fix / intentional / defer` question. The first row that matches decides (**What to fix now** in `findings.md`, same folder as this file):

| Finding | Decision |
|---|---|
| The user already answered `intentional` or `defer` for it in this run | Keep that answer |
| A `[serious]` critic blocker in the second verdict or a later one | Ask, and offer one more critic run after the fix |
| Serious, and its only fix needs a new mechanism or files outside `SCOPE_IN` | Ask: **Complexity Ceiling** or **Escape hatch** (`react-native-triage/SKILL.md`) |
| Serious | `fix` |
| Not serious | The recommendation from `findings.md`: `fix` or `defer` |

- A code-review Spec finding that a requirement is missing or wrong is a failed acceptance criterion, so it is serious.
- Never choose `intentional` yourself. Decide a finding that looks deliberate by the table, and list it in the final report as a candidate. When the user answers `intentional` to a question, Step 5 runs with its approval question.
- Ask about all findings that need it in one message, before any fix. Add files the user approves to `SCOPE_IN`. Then handle all decisions together, as the calling step says.
- Do not start Step 7 while a serious blocker is open. If the user leaves it open, the critic verdict is unresolved.

## Code review (Step 7)

The skip conditions still apply. Otherwise run it without asking. Answer the `code-review` skill's own questions yourself:

- Spec source: as in `code-review-handoff.md`. With `--post-impl` and no ticket, if the skill's lookup finds none, answer that there is none: the Spec axis is skipped with "no spec available".
- "Defer any Standards findings to `TECH_DEBT.md`?": `none`. The table above decides them, and Step 6 handles the rows.

## Acceptance criteria (Step 8)

Do not ask `do now / leave open` or `confirmed / leave open`. Decide:

- `unmet`, fixable inside `SCOPE_IN` without a new mechanism: `do now`, in the one fix round.
- `unmet`, needing more: ask, as for a serious finding in the table above.
- `manual`: leave open and list it.

## Final report (Step 10)

Add this section, also when the run stops early. Write `none` for an empty line:

```
## Auto mode
Scope:                  <accepted automatically | approved by you | derived from git>: <scope statement or files>
Automatic decisions:    <finding, file:line> — <fix | defer> — <reason>
Checks not run:         <command, native build (iOS), or native build (Android)> — <reason>
Fixes no reviewer saw:  <each fix made after the last critic run or after code review, checks and Step 8 fixes included>
Acceptance criteria:    <criterion> — <do now | left open> — <reason>
Intentional candidates: <finding, file:line> — <why it looks deliberate>
Docs not written:       <DEFERRED row or memory> — <no docs folder | no docs repo | repo-doc fallback | other reason>
Docs not committed:     <docs_dir>: <files this run wrote or edited>
Other automatic answers: <question> — <answer>
```

Put this line first under `Next steps`: `- Review the diff before committing. This run committed nothing.` In the `defer` line there, write "Deferred findings" instead of "Findings you marked `defer`".

When docs files were written, add this line after the commit line, except with an in-repo `--docs-dir`, whose files go in the app commit: `- After your review, publish the docs in <docs_dir>: commit only the files listed above, then push (**After writing** in react-native-docs/SKILL.md), or ask me to publish them.`
