# Principal React Native Engineer

A self-contained toolkit that extends Claude Code, Cursor, and opencode with Principal-level React Native / Expo engineering capabilities. Covers architecture, documentation, triage, scaffolding, and stack-radar maintenance.

Install, then follow the path that matches your project.

## 1. Install

```bash
bash react-native-principal/install-react-native-principal.sh                   # all tools
bash react-native-principal/install-react-native-principal.sh --target claude   # Claude only
bash react-native-principal/install-react-native-principal.sh --target cursor   # Cursor only
bash react-native-principal/install-react-native-principal.sh --target opencode # opencode only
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
2. Run `/rn-docs --greenfield` and answer in 3 to 5 sentences: domain, primary users, and the main journeys. That writes `docs/PRODUCT.md` (acceptance criteria), `docs/STRUCTURE.md` (target layout), and `docs/TECH.md`.
3. Run `/rn-scaffold feature auth`, then `/rn-scaffold screen Login --feature auth` and `/rn-scaffold hook useLogin --feature auth`. The default layout is feature-first. For a small app, pass `--arch layer-first`.
4. Fill the TODOs with `/rn-triage "..."`. On a new app, triage is shorter because there is no existing code to map.

### Working on an app that already has code

1. Open the project root: the folder whose `package.json` lists `react-native`.
2. Run `/rn-docs --brownfield`. The agent scans docs and AI rules already in the repo and labels each ADOPT, EXTEND, or CONFLICT. You decide any conflict. Analyzers then run in parallel, one per module, and the three app docs are written. Files a person or another tool already wrote are shown as a diff first.
3. Confirm or reject each proposed memory. Then check `docs/TECH_DEBT.md` and the Stack section of `docs/TECH.md` for frozen or deprecated dependencies.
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
6. Checks `docs/MEMORIES.md` and any intersecting unit `**/docs/MEMORIES.md` to skip known intentional deviations
7. After implementation, invokes `rn-standards-critic` for a final verdict
8. Writes `confirmed` memories and TECH_DEBT entries as needed (creates those files on first write)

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
| `rn-standards-critic` | Reviews a diff against the standards and the stack radar | `/rn-triage` after implementation; `/rn-scaffold` before any file is written | `APPROVED`, `APPROVED_WITH_WARNINGS`, or `BLOCKED` |
| `rn-radar-researcher` | Researches one ecosystem topic and cites sources. Ten topics: framework, navigation, state, storage, animation, styling, testing, build, native modules, linting | `/rn-radar`, one per topic in parallel | Findings report |

### Commands

| Command | What it does | Sub-agent | Skills it loads |
|---------|--------------|-----------|-----------------|
| `/rn` | Routes to one workflow | None | `rn-principal` rules |
| `/rn-triage` | Gate before code, then memories and tech debt. The loop is in section 3 | `rn-standards-critic` | `react-native-standards`, `react-native-triage` |
| `/rn-docs` | Writes the app docs, or `FEATURE.md` with `--scope` | `rn-codebase-analyzer` | `react-native-docs`, `react-native-standards` |
| `/rn-scaffold` | Creates a feature, screen, hook, component, store slice, or API client | `rn-standards-critic` | `react-native-standards`, `react-native-triage` (steps 1–4) |
| `/rn-radar` | Refreshes the stack radar and asks about each proposed change | `rn-radar-researcher` | None. Reads `stack-radar.md` |

### Skills

| Skill | Contents | Loaded by |
|-------|----------|-----------|
| `react-native-standards` | Architecture, stack defaults, clean code, state, performance, testing | `rn-principal` (preloaded), `/rn-triage`, `/rn-docs`, `/rn-scaffold` |
| `react-native-triage` | Seven-step gate, plus a stop when quality cannot be met inside the scope | `rn-principal` (preloaded), `/rn-triage`, `/rn-scaffold` (steps 1–4) |
| `react-native-docs` | Discovery scan (ADOPT / EXTEND / CONFLICT), ownership labels, no overwrite without approval | `/rn-docs` |

`react-native-standards` has five reference files, including `stack-radar.md`. `react-native-docs` has six templates. Every workflow reads `stack-radar.md`. Only `/rn-radar` writes it, and only after you approve each change. `rn-principal` preloads `react-native-standards` and `react-native-triage`.

### Hook

`detect-rn-context` adds a five-point reminder: act as `rn-principal`, run `/rn-triage`, implement `SCOPE_IN` only, and read `MEMORIES.md` and `TECH.md`. When the radar is 90 or more days old, it adds a line to run `/rn-radar`. Turn it off with the switch in [Disable the hook](#disable-the-hook).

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

| Capability | Claude Code | Cursor | opencode |
|------------|-------------|--------|---------|
| Skills (3) | `~/.claude/skills/` | `~/.cursor/skills/` | `~/.config/opencode/skills/` |
| Agents (4) | `~/.claude/agents/` | `~/.cursor/agents/` (symlinks) | `~/.config/opencode/agents/` (`rn-principal` = `primary`, workers = `subagent`) |
| Commands (5) | `~/.claude/commands/` | `~/.cursor/commands/` | `~/.config/opencode/commands/` |
| Hook | `UserPromptSubmit` | `sessionStart` | `chat.message` plugin |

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
- The docs in your apps stay as they are. If the update changed `skills/react-native-docs/`, run `/rn-docs --brownfield` in the app. It regenerates files marked `agent-owned` and shows a diff before it changes any other file.
- A submodule checkout that is not on a branch cannot `git pull`. Run `git submodule update --remote <path>` from the parent repo, then the installer.

This updates the toolkit itself. To refresh the library versions it recommends, run `/rn-radar` (section 4).

### Project docs it creates

Running `/rn-docs` (no `--scope`) in a React Native project produces three required `docs/` files. Two more are created only when there is something to record. Full `/rn-docs` never auto-creates unit FEATURE.md files.

| File | Contents | When |
|------|----------|------|
| `docs/PRODUCT.md` | Domain, flow index, per-flow blocks, open questions | Always (full run). `--scope` may patch the flow index only. |
| `docs/STRUCTURE.md` | Module map, layer boundaries, navigation topology, state ownership | Always (full run). Not written in `--scope` mode. |
| `docs/TECH.md` | Project-rule overrides + stack inventory (Stack section regenerated by `/rn-radar`) | Always (full run). Not written in `--scope` mode. |
| `docs/MEMORIES.md` | Confirmed intentional choices; `/rn-triage` reads this before every session | Lazy — first confirmed/inferred entry whose scope is not one unit |
| `docs/TECH_DEBT.md` | Gap ledger fed by `/rn-triage` DEFERRED items | Lazy — first DEFERRED item or gap found in existing code. Always the app ledger. |

### Feature-scale docs (`/rn-docs --scope`)

`--scope` writes a slim unit set next to the code (or under `docs/flows/` for a layer-first slug). App `STRUCTURE.md` / `TECH.md` are left alone. Journeys already covered by FEATURE.md are indexed in `PRODUCT.md` as `documented-at <path>` — they are not duplicated as flow blocks.

| Invocation | Writes |
|------------|--------|
| `/rn-docs --scope src/features/orders` | `src/features/orders/docs/FEATURE.md` (+ lazy `MEMORIES.md`) |
| `/rn-docs --scope src/shared/lib/fcm` | `src/shared/lib/fcm/docs/FEATURE.md` (+ lazy `MEMORIES.md`) |
| `/rn-docs --scope orders` | `docs/flows/orders/FEATURE.md` (+ lazy `MEMORIES.md`) |

Bare top-level layers (`src/screens`, `src/hooks`, `src/lib`, …) are refused — pass a nested folder or a flow slug.

| File | Contents | When |
|------|----------|------|
| `<unit>/docs/FEATURE.md` | Unit domain, flow index, per-flow blocks, shape, open questions | `--scope` |
| `<unit>/docs/MEMORIES.md` | Intentional choices local to that unit | Lazy — first confirmed/inferred entry for that unit |

`/rn-triage` always reads app `docs/MEMORIES.md`, then any unit MEMORIES.md whose folder intersects the blast radius. `/rn-scaffold` does not create an empty FEATURE.md.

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
