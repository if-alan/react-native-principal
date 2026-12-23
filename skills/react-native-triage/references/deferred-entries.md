# DEFERRED entries

`/rn-implement` Step 6, when docs can be written. Step 6 lists which items get a row.

Before the first row, follow **Writes** in the Docs standard (`react-native-triage/SKILL.md`). If `{docs_dir}/TECH_DEBT.md` does not exist, create it from `react-native-docs/templates/TECH_DEBT.md` and replace the placeholder `TD-0001` / `{{DATE}}` row. It is one ledger per docs branch, never per unit.

Append one row to **Active entries** for each item. Skip an item when an open row for the same file and issue exists. The id is the next free `TD-NNNN` across both tables of the file:

```markdown
| TD-NNNN | {DATE} | {file:line} | {issue} | {standard} | {priority} | open | — |
```

Priority, from the time-bomb guard (triage items) or the check type (findings):
- `high` → frozen/deprecated item
- `medium` → standards gap, boundary leak, or `fail (pre-existing)` check
- `low` → style or minor quality issue

After an `IMPLEMENTED` run, resolve each active row whose issue the diff fixed (the ticket named it, or it sits in `SCOPE_IN` and the issue is gone from the code): move it to **Resolved entries** with the same id, today's date, `—` for the commit, and the file and issue as the note. Move it, because an id left in both tables is reported as a duplicate at the next docs merge. Keep a row you cannot confirm from the diff. List each resolved row in the report.
