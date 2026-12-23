# Repo-doc fallback

`react-native-triage/SKILL.md` uses this for the rest of the session after the user answers `no` to the offer in **When the standard set is absent** (`react-native-docs/SKILL.md`). That section lists the files to read and their precedence.

- `repo_rules_paths`: the rule files, as in every mode.
- `repo_docs_paths`: every other file from that list that exists. Read them all, and pass them to the workers and the critic.
- `product_path`, `structure_path`, `tech_path`, `tech_debt_path`, `feature_path`, and `memories_path` are null. A memories file inside the app is a repo doc, not a `confirmed` memory.
- Write nothing: no `--write`, no `--init`, no installer run, no agent docs in the app, no docs commit. Memories go in `session_accepted`, and `DEFERRED` rows stay in the report.
- Do not repeat the offer, and do not ask for a docs folder.
