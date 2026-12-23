# Memory gate

How to record an intentional finding: `/rn-implement` Step 5 (which holds the approval question) and **After implementation** in `react-native-triage/SKILL.md`.

## The entry to propose

```
Scope: {affected file glob or path}
Type:  deliberate-deviation | business-rule | constraint | preference | gotcha
Memory: {one-line description — max ~200 chars}
Evidence: {file:line}
```

## Write the entry

On a repo-doc fallback, or when the user declined the docs folder or repo, keep the entry in the report only, add the finding to `session_accepted` for every later critic call, and say that it is accepted for this session only, because no memory file was written.

Otherwise follow **Writes** in the Docs standard (`react-native-triage/SKILL.md`), then append a `confirmed` row with the next `M-NNN` id:

- Entire `SCOPE_IN` contained in one `<p>` that already has `{docs_dir}/units/<p>/FEATURE.md` or `{docs_dir}/units/<p>/MEMORIES.md` → `{docs_dir}/units/<p>/MEMORIES.md`. Use `{docs_dir}/flows/<slug>/MEMORIES.md` when every `SCOPE_IN` path matches that file's Scope globs and the flow file already exists.
- Otherwise → `{docs_dir}/MEMORIES.md`

Create a missing file from `react-native-docs/templates/MEMORIES.md`, and replace the placeholder `—` row if the table still has it. Ids are per file, per docs branch.

```markdown
| M-NNN | YYYY-MM-DD | <scope glob> | deliberate-deviation | confirmed | <one-line description> | <file:line> |
```

Memories are the single store of intent: do not copy the entry into `TECH.md`. This prevents the same item from being re-flagged in future triage sessions. `/rn-implement` Step 8 publishes the docs; do not commit here.

## Rule vs code entry

For a choice recorded under **Rule vs code** in `react-native-triage/SKILL.md`: name the rule in the entry, use a Scope that covers every path the pattern applies to, and write it to `{docs_dir}/MEMORIES.md`. When no docs can be written, the entry goes in `session_accepted` instead.
