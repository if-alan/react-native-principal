---
name: react-native-docs
description: Standards for authoring, discovering, and maintaining React Native project documentation. Covers the external per-project docs repo, the discovery-before-authoring protocol, the app three-file doc set, feature-scale FEATURE.md via /rn-docs --scope, lazy memories and tech-debt, ownership markers, and the no-overwrite safety contract. When those files exist, they are the working standard for rn-principal and beat the skills. Use when running /rn-docs, /rn-implement, /rn-scaffold, or /rn-radar, or when reading project docs for a React Native repo.
---

# React Native Docs

Guidance for the `/rn-docs` command and for any agent that authors project documentation in a React Native repo. When the files exist, every `rn-principal` workflow treats them as the working standard.

Agent docs are not stored in the app repo. They live in one git repository per project, under a folder chosen on each machine.

## Docs location

`<docs-root>` is the machine folder. It is not a git repo. Each project gets one docs repo inside it. The docs branch name is the same as the project branch. Each docs branch is its own worktree, so nothing switches branches in a shared checkout.

### Resolve

From the React Native project root, run this skill's `scripts/rn-docs-dir.sh`:

```bash
react-native-docs/scripts/rn-docs-dir.sh --project "<project-root>"
```

Stdout is `key=value` lines. Stderr is progress. Do not fetch.

`<docs-root>` comes from `$RN_DOCS_ROOT`, otherwise the first line of `${XDG_CONFIG_HOME:-~/.config}/rn-principal/docs-root`.

| `mode` | Meaning |
|---|---|
| `unconfigured` | No folder is configured on this machine |
| `missing` | The configured folder does not exist |
| `not-git` | The project is not a git checkout |
| `detached` | Detached HEAD. Stop. Do not read or write agent docs |
| `external` | Use the keys below |

When `mode=external`:

| Key | Meaning |
|---|---|
| `docs_root` | The machine folder |
| `project_key` | Directory name of the docs repo under `docs_root`. A linked worktree still uses the main checkout's folder name. A monorepo app appends its path (`repo/apps/mobile`). Override per clone with `git config rn-docs.key <name>` (stored in the app's `.git/config`, not committed) |
| `docs_repo` | `<docs-root>/<project_key>` |
| `project_branch` | Current project branch. The docs branch has this exact name |
| `default_branch` | The project's `origin/HEAD`, with the `origin/` prefix removed |
| `docs_branch` | Same as `project_branch` |
| `state` | `no-repo`, `new-branch`, `ready`, `no-worktree`, `missing-default`, `no-default`, `initialized`, `exists`, or `created` |
| `docs_dir` | Worktree to read or write. Empty when there is nothing on disk yet |
| `reading_from` | Branch checked out at `docs_dir`. The default branch when `state=new-branch` |
| `worktree_path` | Where this branch's worktree belongs (`<branch>` with `/` replaced by `--`) |

Layout of one docs repo:

```
<docs-root>/<project_key>/
  .bare/                         git directory
  .git                           file: gitdir: ./.bare
  development/                   worktree for branch development
  feature--TJA-2209/             worktree for branch feature/TJA-2209
```

`{docs_dir}` is the worktree for the branch you are reading or writing:

| Was | Is |
|---|---|
| `docs/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md` | `{docs_dir}/<FILE>.md` |
| `<unit>/docs/FEATURE.md` and `MEMORIES.md` | `{docs_dir}/units/<unit>/FEATURE.md` and `MEMORIES.md` |
| `docs/flows/<slug>/` | `{docs_dir}/flows/<slug>/` |

`<unit>` is the source directory relative to the project root, for example `src/features/orders`. A `--scope` value that is not an existing directory is a flow slug and uses `flows/<slug>/`.

`documented-at` paths in PRODUCT.md are relative to `{docs_dir}`, for example `units/src/features/orders/FEATURE.md`. `file:line` citations stay relative to the app repo.

### Which script flag

| When | Flag | Effect |
|---|---|---|
| Hook, or "where are the docs?" | none | Resolve only. Writes nothing |
| Before reading | `--read` | Checks out a worktree if that docs branch already exists locally or as `origin/<branch>`. Does not fetch. If this project branch has no docs branch, `state=new-branch` and `docs_dir` is the default branch's worktree. Read that. Do not create the branch |
| Before writing | `--write` | Creates this docs branch from the default docs branch when it is missing, then checks out its worktree. Does not commit, push, or fetch. If the docs repo does not exist, prints `state=no-repo` and creates nothing |
| After Abu Faruq agrees to create the repo | `--init` | Creates `.bare/`, the `.git` file, and the default branch. The first commit contains only `.gitattributes` (`MEMORIES.md` and `TECH_DEBT.md` are `merge=union`). Requires git >= 2.42. Idempotent. Then run `--write` when `project_branch` is not `reading_from` |
| After a docs merge | `--check-ids <docs_dir>` | Lists `M-` and `TD-` ids that occur more than once in one file. Exit 1 when any exist |

If `origin/<branch>` is already present locally, `--read` and `--write` check that out instead of forking a new line from the default branch. They never `git fetch`.

### Folder not configured

On `mode=unconfigured` or `mode=missing`, ask which folder should hold React Native docs on this machine. Do not invent a default. After he answers, run the installer so the config file and the tool's write permission are set together:

```bash
bash <installer> --docs-root "<absolute-path>" --target <claude|cursor|opencode|antigravity>
```

Find the installer from this skill. If the skill directory is a symlink, resolve it (`readlink`; if the target is relative, join it to the symlink's parent). The installer is `../../install-react-native-principal.sh` from the real skill directory. Pass `--target` for the tool you are running in. If you cannot find the installer, print that command and ask Abu Faruq to run it. Then run the script again.

Do not write agent docs into the app repo. The only exception is an explicit `--docs-dir <path>` on this run, which bypasses `<docs-root>` for that run only.

### Creating the docs repo

On `state=no-repo` from `--write`, ask before `--init`. Say that this creates a git repo and one commit, containing only `.gitattributes`, on `<default_branch>`. On yes, run `--init`, then `--write` if the current branch is not the default branch.

On `missing-default`, or if the script says the default docs branch does not exist, ask to run `--init`. Do not create the repo yourself with `git init`.

### Detached HEAD

Stop. Do not read or write agent docs until the project is on a branch.

### After writing

When Abu Faruq asked for the update, commit and push without asking again. `RN_DOCS_AUTO_PUBLISH=0` turns that off: show `git status --short`, ask before committing, and push only if he then asks.

In `{docs_dir}`:

1. Show `git status --short`. If it is empty, stop. Do not commit.
2. Stage only the docs files this run wrote or edited. Do not stage anything else.
3. Commit there. Subject: `docs: <YYYY-MM-DD>`. The date is the newest `last-updated` among the staged files. If a staged file has no `last-updated`, use today's date. Body: one line naming the files. Do not set upstream.
4. Push: `git push origin <branch>` with no `-u`. Do not fetch. If the push fails, say so and stop. Do not retry with `--force`.

The same steps apply when he asked to change this skill in the toolkit repo (`react-native-principal`, a submodule of `ai-kit`). If its HEAD is detached, run `git switch main` there before editing. Commit only the skill files from that request. Use today's date in the subject. Push that repo. Then commit the new pin (`agent/react-native-principal`) in `ai-kit` and push it. Do not include unrelated dirty files.

Skip this automatic commit when `docs_dir_override` points inside the app repo. Those files belong to the app's own commits.

### Merge

`/rn-docs --merge <branch>` merges docs branch `<branch>` into the docs branch that matches the current project branch. Both directions are valid: feature into the default branch after the code merge, or the default branch into a feature branch to catch up.

1. The source docs branch must exist. The target worktree must be clean (`git status --porcelain` empty). In the app repo, run `git merge-base --is-ancestor <branch> HEAD`. If the app branch is not an ancestor of HEAD, ask before continuing.
2. In the target worktree: `git merge --no-ff --no-commit <branch>`.
3. Conflicts in `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, or any `FEATURE.md`: show each one, propose a resolution, and ask. These files are co-owned.
4. `MEMORIES.md` and `TECH_DEBT.md` use `merge=union`, so they do not get conflict markers. Run `--check-ids` on `{docs_dir}` anyway. A clean merge can still repeat an id.
   - Same id, same row: keep one.
   - Same id, different text: ask.
   - A source-branch row whose id is already used: give it the next free id in that file. Update matching `TD-` references in the Frozen table of `TECH.md`. Sort the active TECH_DEBT table by priority (`high`, `medium`, `low`), then by id.
5. If a conflict is still unresolved, stop. Do not commit. Once every conflict he was asked about is resolved, follow **After writing**. The subject date is still the newest `last-updated`. The body line is `merge <branch>`. On a rejected resolution, `git merge --abort`.
6. Offer to remove the source worktree (`git worktree remove`) and delete the merged branch (`git branch -d`, never `-D`). Default is to keep both.

Ids are a sequence per branch. Renumber only at merge time. A confirmed memory on one branch is invisible to triage on another branch until the docs branches are merged.

---

## Working standard

Project docs that already exist are the standard `rn-principal` works from. They beat `react-native-standards` and the stack radar. They do not beat the repo's `AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, or `.claude/rules/`. A file that does not exist does not block the work and does not invent a rule. Name the missing app files in one line, then continue.

`/rn-docs` may still write when these files are absent; it is what creates them. `/rn-radar` is not blocked. Ecosystem researchers do not load this tree.

### Read set

When `{docs_dir}` is non-empty, read each app file that exists:

| File | What it binds |
|---|---|
| `{docs_dir}/PRODUCT.md` | Domain and journeys. Do not contradict them. |
| `{docs_dir}/STRUCTURE.md` | Module boundaries and where a new file belongs. |
| `{docs_dir}/TECH.md` | Project-rule overrides. The Stack section is inventory, not extra rules. |
| `{docs_dir}/MEMORIES.md` | `confirmed` entries on this docs branch are intentional exceptions. |
| `{docs_dir}/TECH_DEBT.md` | Recorded gaps. Do not implement one unless the ticket names it. |

After the files in scope are known, also read unit docs that apply. Do not read every unit.

- `{docs_dir}/units/<p>/FEATURE.md` and `MEMORIES.md` apply when `<p>` is the directory of a file in scope, or an ancestor of that directory.
- `{docs_dir}/flows/<slug>/FEATURE.md` and `MEMORIES.md` apply when a path in scope matches the `Scope` glob of a row in that flow's `MEMORIES.md`.

If only one of the two files exists in a matching unit, read that one. A `confirmed` memory on another docs branch is not ground truth until `/rn-docs --merge`.

### What wins

1. Repo rules: `AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, `.claude/rules/`.
2. `confirmed` memories on this docs branch.
3. Project docs that exist: `TECH.md` project rules, `STRUCTURE.md`, `PRODUCT.md`, in-scope `FEATURE.md`, and the limits in `TECH_DEBT.md`. On a repo-doc fallback, the other app docs from the section below take this place.
4. `react-native-standards` and `references/stack-radar.md`.

### When the standard set is absent

The standard set is absent when `{docs_dir}` is empty, or when that directory has none of `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`, and no `FEATURE.md` under `units/` or `flows/`.

If the set is absent, look in the app repo for other docs. Use only these paths, not every markdown file:

- `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.cursorrules`
- `.cursor/rules/**/*.{md,mdc}`, `.claude/rules/**/*.md`
- `.github/copilot-instructions.md`
- `.bbflow/config.yaml`, `.bbflow/codebase/**`
- `docs/**/*.md`, `README.md`
- `adr/**/*.md`, `decisions/**/*.md`

If none of those exist, say so in one line and continue with `react-native-standards` and the stack radar. Do not offer. On `unconfigured` or `missing`, ask for the docs folder as **Docs location** describes.

If any exist, offer once per session, before implementation, scaffold, or critique:

> No docs follow the react-native-docs set. This repo has other docs: {paths}. Create the standard set with /rn-docs? (yes / no)

- `yes` → follow `commands/rn-docs.md`. Do not implement until that command finishes, or until he declines later. Ask for the docs folder only on this path.
- `no` → do not ask again this session. Read every file from the list above that exists. Those files are the working standard for this session. They beat `react-native-standards` and the stack radar. `AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, and `.claude/rules/` still win when they disagree with a README, `docs/` file, or ADR. Do not create `{docs_dir}`, do not run the installer, and do not write agent docs. On a later turn, read the same files again and do not repeat the offer.

`/rn-docs` does not use this offer. Running it means he already asked for the standard set. `/rn-radar` does not offer; it keeps researching when the set is absent.

---

## Core principle: discover before authoring

Before writing any file, scan the project for existing documentation sources. Never overwrite a file without proposing a diff and getting explicit approval.

### Discovery scan targets

Scan in this order and classify each hit as `ADOPT`, `EXTEND`, `CONFLICT`, or `MIGRATE`:

| Path pattern | Notes |
|---|---|
| `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.cursorrules` | Always-loaded AI rules — treat as authoritative |
| `.cursor/rules/**/*.{md,mdc}`, `.claude/rules/**/*.md` | Project rules for specific tools |
| `.github/copilot-instructions.md` | GitHub Copilot instructions |
| `.bbflow/config.yaml`, `.bbflow/codebase/**` | bb-flow state if present |
| `{docs_dir}/**/*.md` | Agent docs for this branch, once `docs_dir` exists |
| `docs/**/*.md`, `README.md` | Team docs inside the app. Input only when authoring the standard set. On a repo-doc fallback they are the session standard |
| `adr/**/*.md`, `decisions/**/*.md` | Decision records. Read-only input when authoring. On a repo-doc fallback they are the session standard |
| App files whose frontmatter `updated-by` contains `/rn-` | Previous agent docs left inside the app. Classify as `MIGRATE` |

**ADOPT** — the existing doc already covers what is needed; reference it, do not duplicate.
**EXTEND** — the doc partially covers the area; propose additions only.
**CONFLICT** — two sources disagree; surface the conflict to the user before writing.
**MIGRATE** — an agent doc still inside the app. Offer to copy it into `{docs_dir}`. Ask before deleting it from the app repo.

Team docs inside the app stay there. Do not move a human-authored README, ADR, or `docs/` file unless it is a legacy agent file from the table below.

Ownership lives in each file's frontmatter. Do not maintain a separate provenance index.

---

## Ownership markers

Every generated file starts with a frontmatter block:

```markdown
---
ownership: agent-owned   # or human-owned, co-owned
last-updated: YYYY-MM-DD
updated-by: /rn-docs
---
```

- `agent-owned` — safe to regenerate; do not hand-edit.
- `human-owned` — never overwrite; only append with explicit approval.
- `co-owned` — agent proposes, human approves each change.

The Stack section inside `{docs_dir}/TECH.md` is agent-owned even though the file is co-owned. `/rn-radar` regenerates only the block between `<!-- BEGIN STACK` and `<!-- END STACK -->`.

---

## No-overwrite contract

1. If a target file does not exist → create it (required files only; see lazy files below).
2. If it exists AND is `agent-owned` → regenerate (agent assumes responsibility).
3. If it exists AND is `human-owned` or `co-owned` → **show a diff and ask** before any change.
4. If the file has no `ownership` frontmatter → treat as `human-owned`.

Applies to the app files in `{docs_dir}` and to unit `FEATURE.md` / unit `MEMORIES.md` there.

---

## Doc set

### Required app files (always authored by full `/rn-docs`; not written in `--scope` mode)

| File | Question it answers | Ownership | Regenerated by |
|------|--------------------|-----------|----------------|
| `{docs_dir}/PRODUCT.md` | What does this app serve, and which journeys matter? | co-owned | `/rn-docs` (full). `--scope` may patch the flow index only. |
| `{docs_dir}/STRUCTURE.md` | What shape is this codebase? | co-owned | `/rn-docs` (full only) |
| `{docs_dir}/TECH.md` | What is installed, and which rules override the skill? | co-owned (Stack section agent-owned) | `/rn-docs` (full); Stack section by `/rn-radar` |

### Required unit file (`/rn-docs --scope` only)

| File | Question it answers | Ownership | Regenerated by |
|------|--------------------|-----------|----------------|
| `{docs_dir}/units/<unit>/FEATURE.md` or `{docs_dir}/flows/<slug>/FEATURE.md` | What does this unit serve, and which journeys live here? | co-owned | `/rn-docs --scope` |

See `templates/FEATURE.md`. Full `/rn-docs` (no `--scope`) never auto-creates FEATURE.md files.

When a unit FEATURE.md covers a journey, the app `PRODUCT.md` flow index uses status `documented-at <path>` and must **not** also contain a `## Flow:` block for that journey. `<path>` is relative to `{docs_dir}`.

### Lazy (create only when there is something to record)

| File | Question it answers | Ownership | Created by |
|------|--------------------|-----------|------------|
| `{docs_dir}/MEMORIES.md` | App-wide intentional choices that triage must remember | agent-owned | `/rn-implement` or `/rn-docs` on first confirmed/inferred entry whose scope is not contained in one unit |
| `{docs_dir}/units/<unit>/MEMORIES.md` or `{docs_dir}/flows/<slug>/MEMORIES.md` | Intentional choices local to that unit | agent-owned | `/rn-docs --scope` or `/rn-implement` Memory Gate when the whole SCOPE_IN sits in that unit |
| `{docs_dir}/TECH_DEBT.md` | What gap exists between current and standard? | agent-owned | `/rn-implement` on first DEFERRED item; `/rn-docs` only if brownfield analysis finds gaps. Always the app ledger — never a per-unit file. |

See `templates/` for the exact structure of each file. Do not author an empty MEMORIES.md or TECH_DEBT.md.

### For greenfield projects

Author the three required app files. Humans extend them. Do not create the lazy files. Do not create FEATURE.md unless `--scope` is passed (then author FEATURE.md for that unit only).

### For brownfield projects

Run the discovery scan first. Then:

- Files classified `ADOPT` → skip authoring that concern.
- Files classified `EXTEND` → propose additions.
- Files classified `MIGRATE` → offer to copy into `{docs_dir}`; ask before deleting the app copy.
- Required files that are missing → author from template (app files on full run; FEATURE.md on `--scope`).
- Lazy files → author only when the analyzer YAML has `tech_debt` or confirmed/inferred memories.

Large brownfield repos: group by route group or module, dispatch `rn-codebase-analyzer` in parallel (one per group), collect compact YAML results, then merge into the app documents above. `--scope` dispatches **one** analyzer for that unit.

### Legacy filenames

If the app repo still has the previous seven-file set, fold them into the three required **app** files under `{docs_dir}` (show a diff; do not overwrite without approval). Then ask before deleting the old files from the app repo. Skip this folding during `--scope`.

| Legacy file in the app repo | Fold into |
|-------------|-----------|
| `docs/BUSINESS_FLOWS.md` | `{docs_dir}/PRODUCT.md` |
| `docs/ARCHITECTURE.md` | `{docs_dir}/STRUCTURE.md` |
| `docs/STANDARDS.md` + `docs/STACK.md` | `{docs_dir}/TECH.md` (rules vs Stack section) |
| `docs/README.md` (agent provenance index) | drop — ownership is frontmatter |

Leave team docs in the app. An old `docs/MEMORIES.md` or `docs/TECH_DEBT.md` in the app, and any old unit FEATURE.md, are `MIGRATE` when their frontmatter `updated-by` contains `/rn-`.

---

## MEMORIES.md — special rules

- Only propose `inferred` entries. Never write `confirmed` without user approval.
- One-line per entry; cap at ~200 characters. Longer context belongs in PRODUCT.md, STRUCTURE.md, TECH.md, or the unit FEATURE.md.
- Locations: `{docs_dir}/MEMORIES.md` (app) and `{docs_dir}/units/<unit>/MEMORIES.md` or `{docs_dir}/flows/<slug>/MEMORIES.md`. Same template.
- Ids (`M-NNN`) are a sequence per file, per branch. `/rn-docs --merge` renumbers a collision. Until that merge, a confirmed memory on another branch is not ground truth here.
- `/rn-implement` reads the app files in **Working standard**, then unit `FEATURE.md` and `MEMORIES.md` that apply to the blast radius:
  - `units/<p>/FEATURE.md` and `MEMORIES.md` apply when `<p>` is an ancestor directory of a file in the blast radius (or is that file's directory).
  - `flows/<slug>/FEATURE.md` and `MEMORIES.md` apply when a blast-radius path matches the `Scope` glob of a row in that flow's `MEMORIES.md`.
- Memory Gate writes to the unit file when the entire SCOPE_IN sits under one `<p>` that already has `units/<p>/FEATURE.md` or `units/<p>/MEMORIES.md` (or the matching `flows/<slug>/` pair). Otherwise write to the app file.
- When `/rn-implement` confirms an intent, it appends the `confirmed` entry directly (creating the file from the template if needed). `/rn-docs` may later regenerate the file but must preserve all `confirmed` entries.

---

## When this skill applies

Load when running `/rn-docs`, `/rn-implement`, `/rn-scaffold`, or `/rn-radar`, or when any command reads or writes agent docs for a React Native project. Resolve `{docs_dir}` with `scripts/rn-docs-dir.sh` before reading or writing. Follow **Working standard** whenever `{docs_dir}` is known. The discovery scan and no-overwrite contract are non-negotiable even outside of `/rn-docs`.
