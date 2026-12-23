# Unit and flow docs

`react-native-triage/SKILL.md` Step 3, after the blast radius is listed, and Post-impl scope step 6. **Read set** in `react-native-docs/SKILL.md` says when a `units/<p>/` or `flows/<slug>/` pair applies; use the blast-radius paths, relative to the project root, as the files in scope.

- `<p>` is a source directory of the app, for example `{docs_dir}/units/src/features/orders/`. A route file under `app/` and the feature it re-exports can match different units: read both.
- The `FEATURE.md` files you read become `feature_path`. The `MEMORIES.md` files, with `{docs_dir}/MEMORIES.md`, become `memories_path`.
- Look only under `{docs_dir}`. An agent doc still inside the app is for `/rn-docs` to migrate, not a unit doc.
