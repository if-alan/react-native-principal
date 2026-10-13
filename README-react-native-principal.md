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

Idempotent — safe to run multiple times. Restart your AI tool after installation for hooks to take effect.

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

## Reference

### What it installs

| Component | Type | Description |
|-----------|------|-------------|
| `react-native-standards` | Skill | Architecture patterns, stack preferences, clean code, SOLID, performance, testing |
| `react-native-triage` | Skill | Pre-implementation gate: classification, scope ceiling, quality floor, time-bomb guard |
| `react-native-docs` | Skill | Discovery-before-authoring protocol, app and feature-scale docs, ownership markers, no-overwrite contract |
| `rn-principal` | Agent | Orchestrator persona — routes RN work; spawn workers |
| `rn-codebase-analyzer` | Agent | Analyzes one module, route group, or `--scope` unit; returns structured YAML for docs merge |
| `rn-standards-critic` | Agent | Post-implementation code review against standards and stack radar |
| `rn-radar-researcher` | Agent | Researches one topic area and returns findings for radar review |
| `/rn` | Command | Router — pick triage / docs / scaffold / radar |
| `/rn-triage` | Command | Full triage workflow with memory gate and standards critique |
| `/rn-docs` | Command | Documents a new or existing app, or one feature via `--scope` |
| `/rn-scaffold` | Command | Scaffolds features, screens, hooks, components with pre-write critique |
| `/rn-radar` | Command | Updates the stack radar after parallel research with per-change approval |
| `detect-rn-context` | Hook | Injects context on RN-related prompts; nudges `/rn-radar` when stale |

### Target support

| Capability | Claude Code | Cursor | opencode |
|------------|-------------|--------|---------|
| Skills (3) | `~/.claude/skills/` | `~/.cursor/skills/` | `~/.config/opencode/skill/` |
| Agents (4) | `~/.claude/agents/` | `~/.cursor/agents/` | `~/.config/opencode/agents/` (`rn-principal` = `primary`, workers = `subagent`) |
| Commands (5) | `~/.claude/commands/` | `~/.cursor/commands/` | `~/.config/opencode/commands/` |
| Hook | `UserPromptSubmit` | `beforeSubmitPrompt` | `chat.message` plugin |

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
