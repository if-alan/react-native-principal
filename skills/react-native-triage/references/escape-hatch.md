# Escape hatch message

`react-native-triage/SKILL.md` **Escape hatch**. Show the blocker and both options in this format, then ask the question there:

```
BLOCKER: <file:line> uses <frozen/deprecated API>.
Fixing it to meet the Quality Floor requires touching <additional files>.

Option A — Widen scope:
  Also modify <additional files>. Estimated additional change: <description>. New native build: <yes | no>.

Option B — Contained workaround:
  Implement the minimum fix that does not worsen the frozen usage,
  and add this DEFERRED entry to {docs_dir}/TECH_DEBT.md
  (on a repo-doc fallback, keep it in the report only; do not create the file):
    <file:line> — migrate from <frozen/deprecated API> to <replacement>
```
