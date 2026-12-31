# Principal React Native Engineer

A self-contained toolkit that extends Claude Code, Cursor, opencode, and Antigravity (plus skill and command wrappers for Claude Desktop, Codex, and Gemini) with Principal-level React Native / Expo engineering capabilities. Covers architecture, documentation, opt-in triage, scaffolding, and stack-radar maintenance.

Install, then follow the path that matches your project.

## 1. Install

```bash
bash react-native-principal/install-react-native-principal.sh                      # all tools
bash react-native-principal/install-react-native-principal.sh --target claude      # Claude only
bash react-native-principal/install-react-native-principal.sh --target cursor      # Cursor only
bash react-native-principal/install-react-native-principal.sh --target opencode    # opencode only
bash react-native-principal/install-react-native-principal.sh --target antigravity # Antigravity plugin only
```

Idempotent — safe to run multiple times. Restart your AI tool after installation for hooks to take effect. To update an existing install, see [Update the toolkit](#update-the-toolkit).

### Requirements

| Dependency | Purpose |
|------------|---------|
| `bash` | Pre-installed on macOS and Linux |
| `jq` | Auto-register hooks (`brew install jq` / `apt install jq`) — graceful fallback if missing |

## 2. Pick your starting point

```mermaid
flowchart TD
    install["Install toolkit, restart AI tool"] --> hasCode{"Does the app already have code?"}
    hasCode -->|No| createApp["Create app: npx create-expo-app"]
    createApp --> describeApp["Run /rn-docs, describe the app"]
    describeApp --> scaffoldFeature["Run /rn-scaffold for the first feature"]
    hasCode -->|Yes| mapCode["Run /rn-docs, map the existing code"]
    mapCode --> reviewDocs["Review diffs, confirm memories"]
    scaffoldFeature --> change["Next change"]
    reviewDocs --> change
    change -->|"plain request"| direct["Agent implements it, runs repo checks"]
    change -->|"you run /rn-implement"| workflow["Triage, implementation, critic verdict, memories, tech debt"]
    direct -->|"next ticket"| change
    workflow -->|"next ticket"| change
```

### Starting a new app

1. Create the app with the Expo starter (`npx create-expo-app@latest my-app`), then open that folder. `/rn-docs` stops when `package.json` does not list `react-native`.
2. Run `/rn-docs --greenfield` and answer in 3 to 5 sentences: domain, primary users, and the main journeys. That writes `PRODUCT.md`, `STRUCTURE.md`, and `TECH.md` in the external docs repo (see [Where the docs go](#where-the-docs-go)).
3. Run `/rn-scaffold feature auth`, then `/rn-scaffold screen Login --feature auth` and `/rn-scaffold hook useLogin --feature auth`. The default layout is feature-first. For a small app, pass `--arch layer-first`.
4. Fill the TODOs with a plain request, or with `/rn-implement "..."` for the full workflow. On a new app, triage is shorter because there is no existing code to map.

### Working on an app that already has code

1. Open the project root: the folder whose `package.json` lists `react-native`.
2. Run `/rn-docs --brownfield`. The agent scans docs and AI rules already in the repo and labels each ADOPT, EXTEND, CONFLICT, or MIGRATE. You decide any conflict. Analyzers then run in parallel, one per module, and the three app docs are written outside the app repo. Files a person or another tool already wrote are shown as a diff first.
3. Confirm or reject each proposed memory. Then check `TECH_DEBT.md` and the Stack section of `TECH.md` in the docs worktree for frozen or deprecated dependencies.
4. Optional: `/rn-docs --scope src/features/orders`, or `/rn-docs --scope orders` when the code is layer-first.
5. For the first ticket, describe the change, or run `/rn-implement "<ticket>"` for the full workflow.

Always pass the mode flag. Without one, `/rn-docs` guesses from the contents of `src/`, so an app whose code lives outside `src/` is treated as a new app. If you are not sure where to start, run `/rn` or `@rn-principal`.

## 3. Every change after that

A plain request ("fix X", "add Y") is implemented directly: smallest focused diff, project standards and docs, the repo's real checks, no triage report or critic. The agent still asks before it adds a new mechanism.

The full workflow is opt-in. Run `/rn-implement "<ticket>"` or ask for triage, and the ticket follows this loop: the triage report, you confirm, implementation of `SCOPE_IN` only (built for the code that exists today) + the repo's own checks that must pass, an `rn-standards-critic` verdict (at most two runs per change), your answer per finding, memories and tech debt, an optional `/code-review`, then a check of each acceptance criterion.

In that workflow, the agent stops and waits for your decision when (`--auto`, below, skips some of these):

- the triage report says `Ready to implement: NO`
- the triage report says `Ready to implement: YES` and you answer `yes` or `adjust` to `Proceed with this scope?`
- you must choose between widening scope and a contained workaround recorded as tech debt
- the change needs a new mechanism (a context provider, a global store, a wrapper around a library, a native module or config plugin, an event bus, a new dependency) that the approved scope does not list
- a repo check fails and its fix needs more than `SCOPE_IN`, or a check could not run (run it yourself, or accept the gap). Native changes always need a native build, which lint, types, and Jest do not replace
- a critic or `/code-review` finding needs your answer: `fix`, `intentional`, or `defer`, with the agent's recommendation. A serious finding (security hole, data loss, crash, failed acceptance criterion, failing check) cannot be deferred unless its only fix needs a new mechanism
- `/code-review` can start (`yes` or `no`)
- the docs need a decision: creating the standard set when the app has other docs, choosing the docs folder, or creating the docs repo
- a proposed memory needs confirmation
- an acceptance criterion is not met (`do now` or `leave open`), or only you can confirm it (`confirmed` or `leave open`)

Code already written: `/rn-implement --post-impl`. New files: `/rn-scaffold`.

`--post-impl` takes its scope from git, with no confirmation prompt:
- On a main branch (`develop`, `development`, `main`, `master`, or the `origin/HEAD` branch), the base is `HEAD`, so uncommitted changes and new files are reviewed.
- On any other branch, the base is the nearest main branch. Use `--base <ref>` to choose it yourself, for example `--base development`, or `--base HEAD~1` to review the last commit.

`--auto` runs the workflow from triage through `/code-review` without the routine confirmations, and you review the diff once at the end: `/rn-implement --auto "<ticket>"`. It is off unless you type the flag.

| Point | With `--auto` |
|---|---|
| Scope | Accepted without asking when triage is ready with no open question, possible intentional deviation, or new mechanism. The full report is still shown |
| Check that could not run | Recorded as a gap in the report. A native build that was not run is one gap per platform (iOS, Android), never a pass |
| Critic and `/code-review` findings | The agent applies its own `fix` or `defer` recommendation. It never chooses `intentional` |
| `/code-review` | Always runs, unless a skip condition applies |
| Acceptance criteria | An unmet one is fixed once when the fix fits the scope. One that needs a manual check stays open and is listed. Ticking `met` boxes in the tracker is allowed |
| Docs setup | Not offered. The agent does not ask for a docs folder or create a docs repo. It works from the app's own docs, or from the skills when there are none |
| Docs writes | With a docs repo, tech debt is written as usual, except when the app's own docs are the standard for the run. Otherwise it stays in the report, with the reason |
| Docs publishing | Never committed or pushed, whatever `RN_DOCS_AUTO_PUBLISH` says. The report lists the docs folder, the files, and how to publish them after your review |
| Still asks you | A missing or unknown `--analyzer`, `--implementer`, or `--reviewer` value, a typed `--executor`, `--evaluator`, or `--orchestrator`, a missing ticket, any other question from triage or implementation, a new mechanism, widening scope, a failing check it cannot fix in scope, a serious finding or unmet acceptance criterion it cannot fix in scope, a serious blocker still open after the second critic run, a failed worker, and every memory |
| Still stops | A detached HEAD, and every other stop |
| Final report | Lists the automatic decisions, checks not run, fixes no reviewer saw, acceptance-criteria decisions, possible intentional findings, and docs not written or not committed. Nothing is committed |

With `--post-impl --auto`, there is no scope question to skip: `--auto` applies to docs, checks, findings, and `/code-review`, whose Spec review is skipped when no spec is found.

`--analyzer <model>`, `--implementer <model>`, and `--reviewer <model>` choose the sub-agent models for one run: `/rn-implement --implementer sonnet --reviewer opus "<ticket>"`. Values: `haiku`, `sonnet`, `opus`; on Cursor, also a Cursor model ID such as `composer-2.5`; on Antigravity, also a quoted Gemini name such as `"Gemini Neon (High)"`. Use any of them, with or without the other flags. The [Models](#models) section lists what each one covers.

What `/rn-implement` does when you run it:

1. Classifies the request (bugfix / feature / refactor / migration / new project or module / docs-only)
2. Establishes scope from the ticket (fetched from the tracker when you give an ID or URL) — anything outside is `SCOPE_OUT`
3. Maps the blast radius: files touched, importers, routes, query keys, persisted state, tests, and native config. With a design link, the report lists every screen element with an ID, marked `IN` or `OUT` with a reason; after implementation each `IN` element is compared with the code, and the critic blocks a missing or different one
4. Applies **Scope Ceiling** (do not widen beyond blast radius), **Complexity Ceiling** (no new mechanism or extension point without your approval), and **Quality Floor** (every new line meets current standard)
5. Runs the **time-bomb guard** — refuses any new frozen/deprecated API even when it is the fastest path
6. Reads the repo's own rules (`AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, `.claude/rules/`), whether or not project docs exist. They beat everything below and are always passed to the critic. Then reads the project docs that exist (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`), then unit `FEATURE.md` and memories that apply to the blast radius. Those docs beat the skills. A missing file does not block the ticket. If none of that set exists and the app has other docs, the agent offers once to create it (not in auto mode). Without it, those repo docs are the standard for the session and nothing is written outside the app. Confirmed memories skip known intentional deviations
7. After implementation, runs the scripts `package.json` defines (a failure this change caused is fixed first), then invokes `rn-standards-critic` for a verdict, at most twice per change
8. Writes `confirmed` memories and TECH_DEBT entries as needed (creates those files on first write). A tech-debt row the change fixed moves to Resolved entries. Skips those writes when you declined the standard doc set, or when auto mode runs without it or without a docs repo
9. Checks each acceptance criterion of the ticket against the final code (`met`, `unmet`, or `manual`, with evidence) and ticks the `met` ones, and the `manual` ones you confirm, in the tracker. It changes nothing else in the ticket. Skipped when there are no criteria. Then commits and pushes the docs repo (in auto mode, leaves them uncommitted)

## 4. Keep the stack current

The skill ships with a pre-seeded `react-native-standards/references/stack-radar.md` that reflects the ecosystem as of Oct 2026:

- React Native 0.88 (Strict TypeScript API default, Metro 0.87.1+, Node 22.13+ / AGP 9 / Kotlin 2.0+)
- Expo SDK 58 (RN 0.88, React 19.3, Hermes v1)
- New Architecture mandatory (legacy bridge frozen Jun 2025)
- Expo Router 58, TanStack Query v5, Zustand v5, MMKV, Reanimated 4, NativeWind v4, Jest 30 + RNTL, Maestro

Run `/rn-radar` every 90 days (the hook will remind you) to keep it current. Every proposed update requires your explicit approval — nothing is auto-adopted.

## 5. How the orchestrator works

`rn-principal` implements a plain change request itself and routes everything else to one workflow. The workflow commands start the worker sub-agents, and the main session keeps every question to you. In `/rn-implement`, only `rn-implementer` edits code; the other workers return results, and the orchestrator or the command writes the docs. You can also run `/rn-implement`, `/rn-docs`, `/rn-scaffold`, or `/rn-radar` directly.

`/rn-implement` runs triage and implementation in sub-agents. A tool with no sub-agents (Claude Desktop, Codex, Gemini) runs the same steps inline. Each worker starts with an empty context and reads the docs again, so a small change costs more tokens and time than it would inline.

```mermaid
flowchart TD
    you["You"] --> rnCmd["/rn router"]
    you --> mention["@rn-principal"]
    you -.->|"RN prompt or RN workspace"| hook["detect-rn-context hook"]
    rnCmd --> principal["rn-principal orchestrator"]
    mention --> principal
    hook -.->|"reminder"| context["Load react-native-standards, read project docs"]
    principal -->|"plain change request"| direct["Implements directly"]
    principal -->|"only when you ask"| triageCmd["/rn-implement"]
    principal --> docsCmd["/rn-docs"]
    principal --> scaffoldCmd["/rn-scaffold"]
    principal --> radarCmd["/rn-radar"]
    triageCmd -->|"triage"| triageAgent["rn-triage-analyzer"]
    triageCmd -->|"code, fixes, checks"| implementer["rn-implementer"]
    triageCmd -->|"after implementation"| critic["rn-standards-critic"]
    scaffoldCmd -->|"before writing files"| critic
    docsCmd -->|"one per module, parallel"| analyzer["rn-codebase-analyzer"]
    radarCmd -->|"one per topic, parallel"| researcher["rn-radar-researcher"]
```

### Agents

| Agent | Role | Called by | Returns |
|-------|------|-----------|---------|
| `rn-principal` | Implements plain change requests, routes the rest, enforces a workflow's gates, merges worker results, and writes files | `/rn` or `@rn-principal` | `ROUTED`, `IMPLEMENTED`, `DOCUMENTED`, or `BLOCKED` |
| `rn-triage-analyzer` | Runs the triage gate, read-only | `/rn-implement` Step 2 | `READY`, `NEEDS_INPUT`, or `BLOCKED` |
| `rn-implementer` | Edits code inside the approved scope and runs the repo's checks | `/rn-implement` Step 3 and each `fix` | `DONE`, `NEEDS_INPUT`, or `BLOCKED` |
| `rn-codebase-analyzer` | Reads one module and returns YAML for its shape, flows, tech debt, and proposed memories | `/rn-docs`, one per module in parallel, or one agent with `--scope` | YAML |
| `rn-standards-critic` | Reviews a diff against the project docs that exist, the standards, and the stack radar | `/rn-implement` after implementation; `/rn-scaffold` before any file is written | `APPROVED`, `APPROVED_WITH_WARNINGS`, or `BLOCKED` |
| `rn-radar-researcher` | Researches one ecosystem topic and cites sources. Ten topics: framework, navigation, state, storage, animation, styling, testing, build, native modules, linting | `/rn-radar`, one per topic in parallel | Findings report |

### Commands

| Command | What it does | Sub-agent | Skills it loads |
|---------|--------------|-----------|-----------------|
| `/rn` | Routes to one workflow, or implements a plain change request directly | None | `rn-principal` rules |
| `/rn-implement` | Opt-in full workflow: triage gate before code, the repo's checks, critic verdict, then memories and tech debt. The loop is in section 3 | `rn-triage-analyzer`, `rn-implementer`, `rn-standards-critic` | `react-native-standards`, `react-native-triage`, `react-native-docs` |
| `/rn-docs` | Writes the app docs outside the app repo, `FEATURE.md` with `--scope`, or merges a docs branch with `--merge` | `rn-codebase-analyzer` | `react-native-docs`, `react-native-standards` |
| `/rn-scaffold` | Creates a feature, screen, hook, component, store slice, or API client | `rn-standards-critic` | `react-native-standards`, `react-native-triage` (steps 1–4) |
| `/rn-radar` | Refreshes the stack radar and asks about each proposed change | `rn-radar-researcher` | Reads Working standard in `react-native-docs` when a project docs worktree exists. Researchers do not |

### Skills

| Skill | Contents | Loaded by |
|-------|----------|-----------|
| `react-native-standards` | Architecture, stack defaults, clean code, state, performance, testing | `rn-principal` (preloaded), `/rn-implement`, `/rn-docs`, `/rn-scaffold` |
| `react-native-triage` | Seven-step gate, time-bomb guard, and Escape Hatch. `references/` holds the parts read only when needed: `--post-impl` scope, unit docs, repo-doc fallback, Escape Hatch message, findings, memory gate, DEFERRED entries, design source, Checks, acceptance criteria, auto mode, and the `/code-review` handoff | `rn-principal` (preloaded), `/rn-implement`, `/rn-scaffold` (steps 1–4) |
| `react-native-docs` | Where docs live, the working standard (existing project docs beat the skills), discovery scan (ADOPT / EXTEND / CONFLICT / MIGRATE), ownership labels, no overwrite without approval | `/rn-docs`, and any command that reads or writes agent docs |

`react-native-standards` has five reference files, including `stack-radar.md`. `react-native-docs` has six templates. Every workflow reads `stack-radar.md`. Only `/rn-radar` writes it, and only after you approve each change. `rn-principal` preloads `react-native-standards` and `react-native-triage`.

### Hook

`detect-rn-context` adds a reminder to load `react-native-standards` and read `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md` from the external docs worktree when they exist. It does not start triage or `/rn-implement`. Those files beat the skills. A missing file does not block the work. After the files to touch are known, also read unit `FEATURE.md` and `MEMORIES.md` that apply. The hook does not scan every unit. If that set is absent and the app has other docs, the reminder says to offer once to create it. If you decline, those repo docs beat the skills for the session and the agent does not write a docs repo. If the docs folder is not set and the app has no other docs, the reminder says the agent will ask before reading or writing docs. When the radar is 90 or more days old, it adds a line to run `/rn-radar`. Turn it off with the switch in [Disable the hook](#disable-the-hook).

Strong keywords always fire, including inside a native Android or Flutter project: `react native`, `expo` as a word, `expo.router`, `eas build`, `eas update`, `nativewind`, `turbomodule`, `flashlist`, `legendlist`. Weak keywords are ignored when the working directory is a native Android Gradle project or a Flutter project: `metro`, `hermes`, `jsi`, `fabric`, `mmkv`, `reanimated`, `navigation`…`screen`, `screen`…`navigation`. `metro`, `hermes`, `jsi`, and `fabric` match as whole words, so `Metrorail` and `fabricate` do not fire. Empty folders and monorepo roots without a Gradle or Flutter marker still fire on keywords, so a greenfield prompt such as "create a new expo app" still injects.

Project detection walks upward from the working folder until `/` or `$HOME`. A parent `package.json` that lists `react-native` wins, so `android/` inside an RN app, including deep paths such as `android/app/src/main/java/...`, still counts as RN. A parent `pubspec.yaml` with `flutter:` wins over a nested Flutter `android/` Gradle folder.

- **Claude Code** (`UserPromptSubmit`): every prompt except slash commands and prompts under 10 characters. Fires on React Native keywords (strong always; weak unless the folder is native Android or Flutter), or when the working folder is in a React Native project.
- **Cursor** (`sessionStart`): once per new local chat. Fires when the working folder, or a folder in `workspace_roots`, is in a React Native project (same parent search). A chat opened outside a React Native workspace gets no reminder.
- **opencode** (`chat.message` plugin): React Native keywords only, with the same strong and weak lists and the same word boundaries. The plugin's `chat.message` handler receives the message parts and does not receive a project directory, so it cannot tell a native Android or Flutter tree from an empty folder. Weak keywords therefore still fire there. It does not check `package.json` and does not remind you about the radar.
- **Antigravity** (`PreInvocation`, registered in the plugin's `hooks.json`): the first invocation only (`invocationNum` 0). Skips slash commands and prompts under 10 characters. Does not inspect `.` (the hook cwd is the plugin folder). Fires on React Native keywords, or when the payload's `cwd` or a folder in `workspacePaths` is in a React Native project (same parent search). Needs `jq`; without it the hook does nothing.

### AI tool access

| Agent | Claude Code | Cursor | opencode |
|-------|-------------|--------|----------|
| `rn-principal` | `Read`, `Glob`, `Grep`, `Bash`, `Write`, `Edit`, `Agent`, `AskUserQuestion`, `Skill` | Inherits the tools of the agent that calls it | Primary agent; no extra denies |
| Triage analyzer | Everything except `Write`, `Edit`, `NotebookEdit`, `Agent` | Read-only | `edit` and `task` denied |
| Implementer | Everything except `Agent` | Inherits caller tools | `task` denied |
| Codebase analyzer and critic | `Read`, `Grep`, `Glob` | Read-only | `edit`, `bash`, web, and `task` denied |
| Researcher | Those reads, plus `WebFetch` and `WebSearch` | Read-only, with web search | Web search allowed; `edit`, `bash`, and `task` denied |

Sub-agents set their model in frontmatter; see [Models](#models). Claude Code installs agents as symlinks, or as copies when a permanent model is set. Cursor installs agents as copies, so they do not follow `git pull`; their `model:` line comes from a [Cursor model setting](#cursor-models) or the Cursor default, and is removed for `rn-principal`. opencode writes copies with rewritten frontmatter and uses the caller's model.

## Reference

### Target support

| Capability | Claude Code | Cursor | opencode | Antigravity (Plugin) |
|---|---|---|---|---|
| Skills (3) | `~/.claude/skills/` | `~/.cursor/skills/` | `~/.config/opencode/skills/` | `~/.gemini/config/plugins/react-native-principal/skills/` |
| Agents (6) | `~/.claude/agents/` (symlinks, or copies when a model is set) | `~/.cursor/agents/` (copies; [Cursor default or your model](#cursor-models)) | `~/.config/opencode/agents/` (`rn-principal` = `primary`, workers = `subagent`) | `~/.gemini/config/plugins/react-native-principal/agents/` (native tools; [Antigravity default or your model](#antigravity-models)) |
| Commands (5) | `~/.claude/commands/` | `~/.cursor/commands/` | `~/.config/opencode/commands/` | Exposed as `/rn*` plugin skills (`skills/rn*/SKILL.md`). `rn-implement` also carries the triage standard and its references |
| Hook | `UserPromptSubmit` | `sessionStart` | `chat.message` plugin | `PreInvocation` (`hooks.json`) |

Skills and commands only, with no sub-agents or hook, for the other targets:

| Target | Where |
|---|---|
| `claude-desktop` | Upload zips in `~/.claude-desktop-uploads/` |
| `codex` | `~/.codex/prompts/` (`/prompts:rn-implement`) |
| `gemini` | `~/.gemini/commands/` (`/rn-implement`) |
| `gemini-app` | Upload zips in `~/.gemini/gemini-app-uploads/` |

The `rn-implement` zips also contain the triage standard and its references.

### Update the toolkit

This toolkit is its own Git repo, normally used as the submodule `react-native-principal` of `ai-kit`. To get new commits, update `ai-kit`, run the installer again, and restart your AI tool. Pass the same `--target` you installed with; no flag means every target. Run from the `ai-kit` root:

```bash
git pull
git submodule update --init --recursive
bash react-native-principal/install-react-native-principal.sh   # add your --target
```

The two Git commands alone update the symlinked files: skills, commands, and Claude Code agents or commands that have no permanent model setting. Cursor agents, files with a Claude model setting, the hook script, and everything opencode installs except the skills are copies; they change only when the installer runs.

An older Cursor install may have left agents as symlinks. The next installer run replaces them with copies.

- Commit or stash local changes before you update. `/rn-radar` writes `stack-radar.md` inside this repo, and Git stops an update that would overwrite an uncommitted change.
- Make changes in this repo, not in the installed copies. Edits to a copy do not survive the next run.
- `/rn-triage` is now `/rn-implement`. The installer removes the old command it installed, for the targets you pass, and keeps an `rn-triage` file of your own. The `react-native-triage` skill keeps its name. An uploaded `rn-triage` skill in Claude Desktop or Gemini.app has to be deleted there by hand.
- If another update renames or removes an agent, command, or skill, the installer does not remove the old one. Delete it from the folders in [Target support](#target-support).
- Re-running the installer keeps the docs folder already configured on this machine and prints it. Pass `--docs-root <path>` to point at a different folder. That does not move docs that are already written.
- Agent docs are not in the app repo. If the update changed `skills/react-native-docs/`, run `/rn-docs --brownfield` in the app. It regenerates files marked `agent-owned` in the docs worktree and shows a diff before it changes any other file.

This updates the toolkit itself. To refresh the library versions it recommends, run `/rn-radar` (section 4).

### Uninstall

```bash
bash react-native-principal/install-react-native-principal.sh --uninstall --dry-run   # preview
bash react-native-principal/install-react-native-principal.sh --uninstall             # add --target to limit it to one tool
```

Only files that still match what the installer writes are removed, plus its hook entries (`settings.json` and `hooks.json` are backed up first; needs `jq`). Anything else is kept and listed. The saved docs folder path and its write permissions are removed too; the docs themselves are not touched.

### Where the docs go

Agent docs are not committed to the app. Each machine has its own docs folder, chosen at install time. Nothing in this toolkit hard-codes that path.

| How | What it does |
|-----|----------------|
| Installer prompt | At the end of an interactive install, `Folder untuk docs RN?` Leave it empty to decide later. |
| `--docs-root <path>` | Set or change the folder without a prompt. `~` and relative paths are stored as absolute paths. |
| `RN_DOCS_ROOT` | Overrides the saved folder for one shell. |
| Saved config | `${XDG_CONFIG_HOME:-~/.config}/rn-principal/docs-root`, one path, this machine only. |

A second install keeps the saved folder and prints it. Changing it does not move docs already written. An old path stays in the tool's write allowlist until you remove it.

If the folder sits inside some other git repo, the installer warns you, because a commit there would belong to that repo. An interactive install asks you to confirm.

The agent will not invent a folder. If none is set, it asks, then runs this installer with `--docs-root` after you agree.

Pick a directory that is not inside an app repo and not inside an iCloud-synced folder such as Desktop or Documents. Git and iCloud fight over the same files.

#### One repo per project, one worktree per branch

`<docs-root>` itself is not a git repository. The first time `/rn-docs` or `/rn-implement` needs to write for a project, it asks, then creates one docs repo for that project (`/rn-implement --auto` does neither). The branch name matches the project branch. Each branch is checked out in its own worktree, so the agent never switches branches in one directory.

```
<docs-root>/
  transjakartamobile/
    .bare/                    git directory
    .git                      file: gitdir: ./.bare
    development/              worktree for branch development
      PRODUCT.md  STRUCTURE.md  TECH.md
      MEMORIES.md  TECH_DEBT.md
      units/src/features/orders/FEATURE.md
      flows/orders/FEATURE.md
    feature--TJA-2209/        worktree for branch feature/TJA-2209
```

The project key is the main checkout's folder name (`transjakartamobile`), even when you are in a linked worktree. A monorepo app adds its path (`my-mono/apps/mobile`). Override it per clone, without committing anything to the app:

```bash
git config rn-docs.key my-name
```

The default docs branch follows the app's `origin/HEAD` (for example `development`). Until a feature branch has its own docs branch, reads use that default checkout. The first write creates the feature branch from it. A memory confirmed on one branch is not visible on another until you merge the docs.

`/rn-docs --merge feature/TJA-2209`, run from `development` after the code is merged, merges the docs branch. Conflicts in PRODUCT, STRUCTURE, TECH, and FEATURE are shown for you to accept. MEMORIES and TECH_DEBT use `merge=union`. Afterward the agent renames duplicate `M-` and `TD-` ids. Once the conflicts are resolved, it commits and pushes. It still offers to delete the merged docs branch. The default is to keep it.

When you asked for the docs update, the agent commits and pushes without a second question. The subject is `docs: <YYYY-MM-DD>`, using the newest `last-updated` in the files it just wrote. The push is `git push origin <branch>` with no `-u`. It does not fetch. Set `RN_DOCS_AUTO_PUBLISH=0` to ask before the commit and to push only when you ask. `/rn-implement --auto` never commits or pushes the docs. An update you requested to the skill itself is committed and pushed in the toolkit repo the same way.

#### Files

A full `/rn-docs` writes three files. Two more appear only when there is something to record. It never creates a unit FEATURE.md by itself.

| File | Contents | When |
|------|----------|------|
| `PRODUCT.md` | Domain, flow index, per-flow blocks, open questions | Always (full run). `--scope` may patch the flow index only. |
| `STRUCTURE.md` | Module map, layer boundaries, navigation topology, state ownership | Always (full run). Not written in `--scope` mode. |
| `TECH.md` | Project-rule overrides + stack inventory (Stack section regenerated by `/rn-radar`) | Always (full run). Not written in `--scope` mode. |
| `MEMORIES.md` | Confirmed intentional choices on this branch | Lazy — first confirmed/inferred entry whose scope is not one unit |
| `TECH_DEBT.md` | Gap ledger for this branch | Lazy — first DEFERRED item or gap found in existing code. One ledger per branch, never per unit. |

#### Feature-scale docs (`/rn-docs --scope`)

`--scope` writes under the same worktree. It does not put a `docs/` folder next to the source. App `STRUCTURE.md` and `TECH.md` are left alone. A journey covered by FEATURE.md is indexed in PRODUCT.md as `documented-at <path>`, with `<path>` relative to the worktree.

| Invocation | Writes |
|------------|--------|
| `/rn-docs --scope src/features/orders` | `units/src/features/orders/FEATURE.md` (+ lazy `MEMORIES.md`) |
| `/rn-docs --scope src/shared/lib/fcm` | `units/src/shared/lib/fcm/FEATURE.md` (+ lazy `MEMORIES.md`) |
| `/rn-docs --scope orders` | `flows/orders/FEATURE.md` (+ lazy `MEMORIES.md`) |

Bare top-level layers (`src/screens`, `src/hooks`, `src/lib`, …) are refused — pass a nested folder or a flow slug.

`/rn-implement` reads the app docs that exist for this branch (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`). It then reads `units/<p>/FEATURE.md` and `MEMORIES.md` when `<p>` contains a file in the blast radius, and `flows/<slug>/FEATURE.md` and `MEMORIES.md` when a row's Scope glob matches. A missing file does not block the ticket. `/rn-scaffold` does not create an empty FEATURE.md.

Pass `--docs-dir <path>` (to `/rn-docs` or `/rn-implement`) only when you explicitly want this run to write somewhere else, including inside the app. That bypasses `<docs-root>` for that run.

#### Remote, a new machine, and cleanup

Each docs repo has its own private remote. Create the remote empty (no generated README). After the first `/rn-docs` on the default branch:

```bash
git -C <docs-root>/<project>/<default-branch> remote add origin <private-url>
git -C <docs-root>/<project>/<default-branch> push origin <default-branch>
```

On another machine, clone that repo as a bare repo and add the worktree you need. A normal `git clone` will not recreate this layout.

```bash
mkdir -p <docs-root>/<project>
git clone --bare <private-url> <docs-root>/<project>/.bare
printf 'gitdir: ./.bare\n' > <docs-root>/<project>/.git
git --git-dir=<docs-root>/<project>/.bare worktree add <docs-root>/<project>/<default-branch> <default-branch>
```

Then run the installer on that machine and give it the same `<docs-root>` role (the path can differ). Point `--docs-root` at the parent folder, not at the project repo.

Remove a worktree you no longer need from anywhere inside the docs repo:

```bash
git worktree remove <docs-root>/<project>/feature--TJA-2209
git worktree prune
```

`/rn-docs --merge` offers this for a branch you just merged. It uses `git branch -d`, so a branch that is not merged is kept.

#### Permissions

Writes land outside the app workspace, so the tools ask unless the installer has registered the folder.

| Tool | What the installer adds |
|------|-------------------------|
| Claude Code | `permissions.additionalDirectories` in `~/.claude/settings.json` |
| Cursor | `additionalReadwritePaths` in `~/.cursor/sandbox.json` (`type` must be `workspace_readwrite`, which is the default) |
| opencode | No directory entry. The plugin tells the agent to run `rn-docs-dir.sh`. |

Cursor still asks before each file the agent edits outside the open workspace (External-File Protection). `git worktree add` and `git commit` in `<docs-root>` may also need approval if the sandbox refuses them. Approve those when they appear. There is no folder-wide "always allow" for that file protection.

#### Turn the external docs off

Delete `${XDG_CONFIG_HOME:-~/.config}/rn-principal/docs-root` and unset `RN_DOCS_ROOT`. The agent then asks for a folder before it reads or writes docs, and it does not fall back to the app's `docs/` directory.

### Disable the hook

```bash
export RN_AGENT_DISABLED=1
```

The hook exits 0 immediately when this is set. No chat interruption.

### Models

Sub-agents set their model in frontmatter. The table shows the repo defaults for Claude Code; Cursor has [its own](#cursor-models), and so does [Antigravity](#antigravity-models). The main session uses whatever model the user selected, unless the command or skill sets one (see the table).

| Agent | Model | Set by |
|---|---|---|
| `rn-triage-analyzer` | `sonnet` | `model: sonnet` in frontmatter (automatic) |
| `rn-codebase-analyzer` | `sonnet` | `model: sonnet` in frontmatter (automatic) |
| `rn-implementer` | `haiku` | `model: haiku` in frontmatter (automatic) |
| `rn-standards-critic` | `opus` | `model: opus` in frontmatter (automatic) |
| `rn-radar-researcher` | `opus` | `model: opus` in frontmatter (automatic) |
| `/rn-implement` | `sonnet` | `model: sonnet` in the command frontmatter. Applies only to the turn where you type `/rn-implement`; after you answer a question, the session model applies again. Run `/model` first with the same model to keep the orchestrator on it throughout |
| `react-native-triage` skill (typed as `/react-native-triage`) | `opus` | `model: opus` in the skill frontmatter. Scope gate only |
| `rn-principal`, `/rn` | session model | not set (follows `/model`) |

Recommended for the main session, not enforced:
- Triage typed as `/react-native-triage`: `opus`
- `/rn-implement`: `sonnet`, the same as the orchestrator default. `/model` does not change its sub-agents: for a complex ticket, add `--implementer sonnet`
- Complex implementation without the workflow: `sonnet`
- Scaffold and small changes: `haiku`

Change a sub-agent's model: set it with the installer (below), or ask in the prompt (for example "use sonnet for the critic"). Claude Code resolves a per-call model before frontmatter.

Set it permanently on Claude Code (see also [Cursor models](#cursor-models) and [Antigravity models](#antigravity-models)):

```bash
bash react-native-principal/install-react-native-principal.sh --target claude --implementer sonnet --reviewer opus
```

| Flag | Sets the model of | Repo default |
|---|---|---|
| `--orchestrator` | The `/rn-implement` command | `sonnet` |
| `--analyzer` | `rn-triage-analyzer` | `sonnet` |
| `--implementer` | `rn-implementer` | `haiku` |
| `--reviewer` | `rn-standards-critic` (also in `/rn-scaffold`) and both `/code-review` sub-agents | `opus` |

- Values: `haiku`, `sonnet`, `opus`, or `default` (back to the repo default). `--implementer=sonnet` works too.
- The choice is saved in `~/.config/ai-kit/react-native-principal-models`. Later runs without the flags reuse it. One flag leaves the other roles as they were.
- A file with a setting is installed as a copy with its `model:` line replaced, so it does not follow `git pull` until you re-run the installer. Files without a setting stay symlinks. A copy you edited by hand is backed up before it is replaced.
- The orchestrator model applies only to the turn where you type `/rn-implement`. Run `/model` too to keep it for the whole run.
- `--uninstall` removes the copies and the saved choice.

Precedence: a per-run flag, then this permanent setting, then the repo default.

For one `/rn-implement` run, use the model flags of the command:

| Flag | Sub-agents | Without the flag |
|---|---|---|
| `--analyzer` | `rn-triage-analyzer` | permanent setting, else `sonnet` |
| `--implementer` | `rn-implementer` | permanent setting, else `haiku` |
| `--reviewer` | `rn-standards-critic` and both `/code-review` sub-agents | permanent setting, else `opus` (`/code-review`: the installed critic's model) |

There is no per-run flag for the orchestrator: use the installer's `--orchestrator`, or `/model` for the session (it applies after your first answer, see the table above). The flags are ignored, with a message, where the tool cannot choose the model per sub-agent or the work runs inline. A cheaper reviewer together with `--auto` weakens the only code review before yours.

For one `/rn-radar` run, `--model <haiku|sonnet|opus>` chooses the `rn-radar-researcher` model: `/rn-radar --model sonnet`. Without it, the installed agent's model applies: `opus` on Claude Code, the [Cursor default](#cursor-models) on Cursor, the [Antigravity default](#antigravity-models) on Antigravity (where `--model` also takes a quoted Gemini name). It is ignored, with a message, where the tool cannot choose the model per sub-agent or the research runs inline.

On Claude Code, official docs ([sub-agents](https://code.claude.com/docs/en/sub-agents), [environment variables](https://code.claude.com/docs/en/env-vars)) resolve a sub-agent model in this order: the per-invocation model, then the definition's `model` field, then `CLAUDE_CODE_SUBAGENT_MODEL`, then the session model. `CLAUDE_CODE_SUBAGENT_MODEL` therefore does not override frontmatter `model`. Set `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` as well to force one model onto every sub-agent (requires Claude Code v2.1.257 or later). opencode uses the session or caller model. Cursor is covered below.

Notes:
- `haiku`, the default for `rn-implementer`, needs Claude Code v2.1.293 or later, when Haiku 5.5 became the default Haiku model. Older versions can fail with a model error. On those, install with `--implementer sonnet`. The version floor is taken from the Claude Code changelog for 2.1.293; the Android toolkit uses the same wording for its implementer.
- Cursor, opencode, and Antigravity do not read Claude aliases. The Cursor installer replaces them with [Cursor model IDs](#cursor-models), or removes the line so the agent inherits the caller's model. For opencode and Antigravity, the installer writes frontmatter without `model:`; Antigravity agents other than `rn-principal` name a [Gemini model](#antigravity-models) in their description instead.
- Models change over time. Check the current IDs in the Claude Code model config before changing the aliases.

#### Cursor models

A plain install writes these defaults into the `~/.cursor/agents` copies (defined in `cursor_default_model` in the installer):

| Agent | Cursor default | Flag |
|---|---|---|
| `rn-triage-analyzer` | `grok-4.7-medium` | `--cursor-analyzer` |
| `rn-implementer` | `grok-4.7-medium` | `--cursor-implementer` |
| `rn-codebase-analyzer` | `grok-4.7-medium` | none |
| `rn-standards-critic` | `grok-4.7-high` | `--cursor-reviewer` |
| `rn-radar-researcher` | `grok-4.7-high` | none |
| `rn-principal` | no `model:` line (inherits) | none |

Change one permanently:

```bash
bash react-native-principal/install-react-native-principal.sh --target cursor --cursor-implementer composer-2.5 --cursor-reviewer 'claude-opus-5[effort=high,context=300k]'
```

- Values: a model ID from `cursor-agent --list-models`, optionally with `[key=value,...]` options (quote it in the shell); `default` removes the setting and returns to the default above; `inherit` writes `model: inherit`, so the agent follows the session model. Claude aliases are rejected. The installer checks the shape of the ID, not that the model exists.
- `--cursor-reviewer` also sets the model of both `/code-review` sub-agents.
- There is no `--cursor-orchestrator`: Cursor command files have no `model` field. Pick that model in Cursor's model picker.
- The choice is saved in `~/.config/ai-kit/react-native-principal-cursor-models`, separate from the Claude setting. Later runs reuse it. `--target all` accepts Claude and Cursor flags together.
- A copy you edited by hand is backed up before it is replaced. `--uninstall` removes the unedited copies (also ones from an older installer) and the saved choice, and keeps edited ones.
- Per [Cursor's sub-agent docs](https://cursor.com/docs/subagents), a model that is blocked or unavailable falls back to another one without an error, and the agent that launches a sub-agent may name a different model.
- The Cursor CLI does not load the user folder: `cursor-agent` 2026.12.15 offers sub-agents from a project's `.cursor/agents/` but not from `~/.cursor/agents/`. Cursor's docs say the editor loads the user folder; that was not tested here. For the CLI, use `--cursor-project`:

```bash
bash react-native-principal/install-react-native-principal.sh --target cursor --cursor-project ~/code/my-app
bash react-native-principal/install-react-native-principal.sh --target cursor --cursor-project ~/code/my-app --uninstall --dry-run
```

- It also copies the six agents into `<path>/.cursor/agents/`, with the same models. Re-run it for each project after `git pull` or a model change. A file you edited is backed up before it is replaced.
- With `--uninstall`, it removes the unedited project copies **and** the normal uninstall for the target runs too. Preview with `--dry-run`.
- In a git repo, the installer hides the copies by adding a marked `**/.cursor/agents/rn-*` block to the file printed by `git rev-parse --git-path info/exclude`, never `.gitignore`. It adds nothing outside git or when the project already tracks such files. All worktrees share that file, so `--uninstall` keeps the block while another installed worktree or subfolder of the repo still has copies.

#### Antigravity models

A plain install names these models in the plugin's agent descriptions (defined in `antigravity_default_model` in the installer):

| Agent | Antigravity default | Flag |
|---|---|---|
| `rn-triage-analyzer` | Gemini Neon (Medium) | `--antigravity-analyzer` |
| `rn-implementer` | Gemini Helium (High) | `--antigravity-implementer` |
| `rn-standards-critic` | Gemini Carbon (Medium) | `--antigravity-reviewer` |
| `rn-radar-researcher` | Gemini Neon (Medium) | `--antigravity-researcher` |
| `rn-codebase-analyzer` | Gemini Neon (Medium) | `--antigravity-codebase` |
| `rn-principal` | no named model (follows the session model) | none |

Carbon (Medium) reviews because it makes up fewer answers in published tests, but it may miss more, and it may use more quota than Neon. Google publishes no figure. To review with Neon instead:

```bash
bash react-native-principal/install-react-native-principal.sh --target antigravity --antigravity-reviewer "Gemini Neon (High)"
```

- Values: a quoted Gemini name from the second column of `agy models`; `default` returns to the default above; `inherit` names no model, so the agent follows the session model. The installer checks the shape of the name, not that the model exists. Model IDs, tiers, Claude models, and Orchestrator are rejected.
- This is an instruction, not an enforced setting. Antigravity's `model:` field takes only tiers (`inherit`, `flash`, `pro`) and overrides the model of a call, so the installer leaves it out. The description asks the calling agent to pass the model to `invoke_subagent`, and to omit it when it is not available; the sub-agent then uses the session model. A model you name in the prompt wins.
- `rn-principal` names no model, so it follows the session model, or the caller's model when another agent starts it. `/rn` and `/rn-implement` run as skills in the main session and use the session model: set it with `/model` or `agy --model gemini-4-neon-high`. There is no `--antigravity-orchestrator`, because skills have no `model` field.
- Requirements: a Gemini model in the main session and a personal Google Account. These settings have not been tested in a live Antigravity session.
- `--antigravity-reviewer` also sets the model of both `/code-review` sub-agents, so one full run can start Carbon three times or more.
- The choice is saved in `~/.config/ai-kit/react-native-principal-antigravity-models`, and later runs reuse it. `--target all` accepts it together with the Claude and Cursor flags. `--uninstall` removes it.
- Every install rewrites the agent files in the plugin folder, without a backup. Use the flags instead of editing them.
