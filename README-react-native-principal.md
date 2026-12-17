# Principal React Native Engineer

A self-contained toolkit that extends Claude Code, Cursor, opencode, and Antigravity with Principal-level React Native / Expo engineering capabilities. Covers architecture, documentation, triage, scaffolding, and stack-radar maintenance.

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
    scaffoldFeature --> triage["Run /rn-triage for each change"]
    reviewDocs --> triage
    triage --> critic["Critic verdict, memories, tech debt"]
    critic -->|"next ticket"| triage
```

### Starting a new app

1. Create the app with the Expo starter (`npx create-expo-app@latest my-app`), then open that folder. `/rn-docs` stops when `package.json` does not list `react-native`.
2. Run `/rn-docs --greenfield` and answer in 3 to 5 sentences: domain, primary users, and the main journeys. That writes `PRODUCT.md`, `STRUCTURE.md`, and `TECH.md` in the external docs repo (see [Where the docs go](#where-the-docs-go)).
3. Run `/rn-scaffold feature auth`, then `/rn-scaffold screen Login --feature auth` and `/rn-scaffold hook useLogin --feature auth`. The default layout is feature-first. For a small app, pass `--arch layer-first`.
4. Fill the TODOs with `/rn-triage "..."`. On a new app, triage is shorter because there is no existing code to map.

### Working on an app that already has code

1. Open the project root: the folder whose `package.json` lists `react-native`.
2. Run `/rn-docs --brownfield`. The agent scans docs and AI rules already in the repo and labels each ADOPT, EXTEND, CONFLICT, or MIGRATE. You decide any conflict. Analyzers then run in parallel, one per module, and the three app docs are written outside the app repo. Files a person or another tool already wrote are shown as a diff first.
3. Confirm or reject each proposed memory. Then check `TECH_DEBT.md` and the Stack section of `TECH.md` in the docs worktree for frozen or deprecated dependencies.
4. Optional: `/rn-docs --scope src/features/orders`, or `/rn-docs --scope orders` when the code is layer-first.
5. For the first ticket, run `/rn-triage "<ticket>"`.

Always pass the mode flag. Without one, `/rn-docs` guesses from the contents of `src/`, so an app whose code lives outside `src/` is treated as a new app. If you are not sure where to start, run `/rn` or `@rn-principal`.

## 3. Every change after that

Each ticket is the same loop: `/rn-triage "<ticket>"`, the triage report, you confirm, implementation of `SCOPE_IN` only, an `rn-standards-critic` verdict, then memories and tech debt. The next ticket starts the loop again.

The agent stops and waits for your decision when:

- the triage report says `Ready to implement: NO`
- you must choose between widening scope and a workaround recorded as tech debt
- a critic finding may be intentional
- a proposed memory needs confirmation

Code already written: `/rn-triage --post-impl`. New files: `/rn-scaffold`.

`/rn-triage` is the mandatory gate before any code change:

1. Classifies the request (bugfix / feature / refactor / migration / new project or module / docs-only)
2. Establishes scope from the ticket — anything outside is `SCOPE_OUT`
3. Maps the blast radius (files touched + consumers)
4. Applies **Scope Ceiling** (do not widen beyond blast radius) and **Quality Floor** (every new line meets current standard)
5. Runs the **time-bomb guard** — refuses any frozen/deprecated API even when it is the fastest path
6. Reads the project docs that exist (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`), then unit `FEATURE.md` and memories that apply to the blast radius. Those docs beat the skills. A missing file does not block the ticket. If none of that set exists and the app has other docs, the agent offers once to create it. If you decline, those repo docs are the standard for the session and nothing is written outside the app. Confirmed memories skip known intentional deviations
7. After implementation, invokes `rn-standards-critic` for a final verdict
8. Writes `confirmed` memories and TECH_DEBT entries as needed (creates those files on first write). Skips those writes when you declined the standard doc set

## 4. Keep the stack current

The skill ships with a pre-seeded `react-native-standards/references/stack-radar.md` that reflects the ecosystem as of Sep 2026:

- React Native 0.87 (Strict TypeScript API default, Metro 0.87, Node 22 / AGP 9 / Kotlin 2.0+)
- Expo SDK 56 (RN 0.85, React 19.2, Hermes v1)
- New Architecture mandatory (legacy bridge frozen Jun 2025)
- Expo Router v4, TanStack Query v5, Zustand v5, MMKV, Reanimated 4, NativeWind v4, Jest 30 + RNTL, Maestro

Run `/rn-radar` every 90 days (the hook will remind you) to keep it current. Every proposed update requires your explicit approval — nothing is auto-adopted.

## 5. How the orchestrator works

`rn-principal` routes each request to one workflow. The workflow commands start the worker sub-agents. Workers return results and do not write files; the orchestrator or the command writes them. You can also run `/rn-triage`, `/rn-docs`, `/rn-scaffold`, or `/rn-radar` directly.

```mermaid
flowchart TD
    you["You"] --> rnCmd["/rn router"]
    you --> mention["@rn-principal"]
    you -.->|"RN prompt or RN workspace"| hook["detect-rn-context hook"]
    rnCmd --> principal["rn-principal orchestrator"]
    mention --> principal
    hook -.->|"reminder"| principal
    principal --> triageCmd["/rn-triage"]
    principal --> docsCmd["/rn-docs"]
    principal --> scaffoldCmd["/rn-scaffold"]
    principal --> radarCmd["/rn-radar"]
    triageCmd -->|"after implementation"| critic["rn-standards-critic"]
    scaffoldCmd -->|"before writing files"| critic
    docsCmd -->|"one per module, parallel"| analyzer["rn-codebase-analyzer"]
    radarCmd -->|"one per topic, parallel"| researcher["rn-radar-researcher"]
```

### Agents

| Agent | Role | Called by | Returns |
|-------|------|-----------|---------|
| `rn-principal` | Routes the request, enforces the gates, merges worker results, and writes files | `/rn`, `@rn-principal`, or the hook reminder | `ROUTED`, `IMPLEMENTED`, `DOCUMENTED`, or `BLOCKED` |
| `rn-codebase-analyzer` | Reads one module and returns YAML for its shape, flows, tech debt, and proposed memories | `/rn-docs`, one per module in parallel, or one agent with `--scope` | YAML |
| `rn-standards-critic` | Reviews a diff against the project docs that exist, the standards, and the stack radar | `/rn-triage` after implementation; `/rn-scaffold` before any file is written | `APPROVED`, `APPROVED_WITH_WARNINGS`, or `BLOCKED` |
| `rn-radar-researcher` | Researches one ecosystem topic and cites sources. Ten topics: framework, navigation, state, storage, animation, styling, testing, build, native modules, linting | `/rn-radar`, one per topic in parallel | Findings report |

### Commands

| Command | What it does | Sub-agent | Skills it loads |
|---------|--------------|-----------|-----------------|
| `/rn` | Routes to one workflow | None | `rn-principal` rules |
| `/rn-triage` | Gate before code, then memories and tech debt. The loop is in section 3 | `rn-standards-critic` | `react-native-standards`, `react-native-triage` |
| `/rn-docs` | Writes the app docs outside the app repo, `FEATURE.md` with `--scope`, or merges a docs branch with `--merge` | `rn-codebase-analyzer` | `react-native-docs`, `react-native-standards` |
| `/rn-scaffold` | Creates a feature, screen, hook, component, store slice, or API client | `rn-standards-critic` | `react-native-standards`, `react-native-triage` (steps 1–4) |
| `/rn-radar` | Refreshes the stack radar and asks about each proposed change | `rn-radar-researcher` | Reads Working standard in `react-native-docs` when a project docs worktree exists. Researchers do not |

### Skills

| Skill | Contents | Loaded by |
|-------|----------|-----------|
| `react-native-standards` | Architecture, stack defaults, clean code, state, performance, testing | `rn-principal` (preloaded), `/rn-triage`, `/rn-docs`, `/rn-scaffold` |
| `react-native-triage` | Seven-step gate, plus a stop when quality cannot be met inside the scope | `rn-principal` (preloaded), `/rn-triage`, `/rn-scaffold` (steps 1–4) |
| `react-native-docs` | Where docs live, the working standard (existing project docs beat the skills), discovery scan (ADOPT / EXTEND / CONFLICT / MIGRATE), ownership labels, no overwrite without approval | `/rn-docs`, and any command that reads or writes agent docs |

`react-native-standards` has five reference files, including `stack-radar.md`. `react-native-docs` has six templates. Every workflow reads `stack-radar.md`. Only `/rn-radar` writes it, and only after you approve each change. `rn-principal` preloads `react-native-standards` and `react-native-triage`.

### Hook

`detect-rn-context` adds a reminder: act as `rn-principal`, run `/rn-triage`, implement `SCOPE_IN` only, and read `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md` from the external docs worktree when they exist. Those files beat the skills. A missing file does not block the work. After the files to touch are known, also read unit `FEATURE.md` and `MEMORIES.md` that apply. The hook does not scan every unit. If that set is absent and the app has other docs, the reminder says to offer once to create it. If you decline, those repo docs beat the skills for the session and the agent does not write a docs repo. If the docs folder is not set and the app has no other docs, the reminder says the agent will ask before reading or writing docs. When the radar is 90 or more days old, it adds a line to run `/rn-radar`. Turn it off with the switch in [Disable the hook](#disable-the-hook).

- **Claude Code** (`UserPromptSubmit`): every prompt except slash commands and prompts under 10 characters. Fires on React Native keywords, or when the working folder's `package.json` lists `react-native`.
- **Cursor** (`sessionStart`): once per new local chat. Fires when the working folder, or a folder in `workspace_roots`, is a React Native project. A chat opened outside a React Native workspace gets no reminder.
- **opencode** (`chat.message` plugin): React Native keywords only. It does not check `package.json` and does not remind you about the radar.

### AI tool access

| Agent | Claude Code | Cursor | opencode |
|-------|-------------|--------|----------|
| `rn-principal` | `Read`, `Glob`, `Grep`, `Bash`, `Write`, `Edit`, `Agent`, `AskUserQuestion`, `Skill` | Inherits the tools of the agent that calls it | Primary agent; no extra denies |
| Analyzer and critic | `Read`, `Grep`, `Glob` | Read-only | `edit`, `bash`, web, and `task` denied |
| Researcher | Those reads, plus `WebFetch` and `WebSearch` | Read-only, with web search | Web search allowed; `edit`, `bash`, and `task` denied |

Agents inherit the session model. Claude Code and Cursor install every agent as a symlink. On Claude Code, `CLAUDE_CODE_SUBAGENT_MODEL` overrides that default; see [Subagent model](#subagent-model). opencode writes copies with rewritten frontmatter and uses the caller's model.

## Reference

### Target support

| Capability | Claude Code | Cursor | opencode | Antigravity (Plugin) |
|---|---|---|---|---|
| Skills (3) | `~/.claude/skills/` | `~/.cursor/skills/` | `~/.config/opencode/skills/` | `~/.gemini/config/plugins/react-native-principal/skills/` |
| Agents (4) | `~/.claude/agents/` | `~/.cursor/agents/` (symlinks) | `~/.config/opencode/agents/` (`rn-principal` = `primary`, workers = `subagent`) | `~/.gemini/config/plugins/react-native-principal/agents/` (native tools) |
| Commands (5) | `~/.claude/commands/` | `~/.cursor/commands/` | `~/.config/opencode/commands/` | Exposed as `/rn*` plugin skills (`skills/rn*/SKILL.md`) |
| Hook | `UserPromptSubmit` | `sessionStart` | `chat.message` plugin | `PreInvocation` (`hooks.json`) |

### Update the toolkit

When this repo has new commits, pull them, run the installer again, and restart your AI tool. Pass the same `--target` you installed with; no flag means all three tools.

```bash
git pull
bash react-native-principal/install-react-native-principal.sh   # add your --target
```

`git pull` alone updates the symlinked files: skills, commands, and the Claude Code and Cursor agents. The hook script and everything opencode installs except the skills are copies; they change only when the installer runs.

An older Cursor install may have left the three workers as plain files. The next installer run backs those files up as `*.bak-<timestamp>` and replaces them with symlinks.

- Commit or stash local changes before you pull. `/rn-radar` writes `stack-radar.md` inside this repo, and Git stops a pull that would overwrite an uncommitted change.
- Make changes in this repo, not in the installed copies. Edits to a copy do not survive the next run.
- If an update renames or removes an agent, command, or skill, the installer does not remove the old one. Delete it from the folders in [Target support](#target-support).
- Re-running the installer keeps the docs folder already configured on this machine and prints it. Pass `--docs-root <path>` to point at a different folder. That does not move docs that are already written.
- Agent docs are not in the app repo. If the update changed `skills/react-native-docs/`, run `/rn-docs --brownfield` in the app. It regenerates files marked `agent-owned` in the docs worktree and shows a diff before it changes any other file.
- A submodule checkout that is not on a branch cannot `git pull`. Run `git submodule update --remote <path>` from the parent repo, then the installer.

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

`<docs-root>` itself is not a git repository. The first time `/rn-docs` or `/rn-triage` needs to write for a project, it asks, then creates one docs repo for that project. The branch name matches the project branch. Each branch is checked out in its own worktree, so the agent never switches branches in one directory.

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

When you asked for the docs update, the agent commits and pushes without a second question. The subject is `docs: <YYYY-MM-DD>`, using the newest `last-updated` in the files it just wrote. The push is `git push origin <branch>` with no `-u`. It does not fetch. Set `RN_DOCS_AUTO_PUBLISH=0` to ask before the commit and to push only when you ask. An update you requested to the skill itself is committed and pushed in the toolkit repo the same way.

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

`/rn-triage` reads the app docs that exist for this branch (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, `TECH_DEBT.md`). It then reads `units/<p>/FEATURE.md` and `MEMORIES.md` when `<p>` contains a file in the blast radius, and `flows/<slug>/FEATURE.md` and `MEMORIES.md` when a row's Scope glob matches. A missing file does not block the ticket. `/rn-scaffold` does not create an empty FEATURE.md.

Pass `--docs-dir <path>` only when you explicitly want this run to write somewhere else, including inside the app. That bypasses `<docs-root>` for that run.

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

### Subagent model

Workers use the session model. On Claude Code, set `CLAUDE_CODE_SUBAGENT_MODEL` when `/rn-docs` or `/rn-radar` fans out many agents and you want them on a cheaper model, for example `sonnet`. Put it in the `env` block of `~/.claude/settings.json`:

```json
{
  "env": {
    "CLAUDE_CODE_SUBAGENT_MODEL": "sonnet"
  }
}
```

Set only that variable. `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` applies one model to every subagent, including ones outside this toolkit. Cursor and opencode use the session or caller model.
