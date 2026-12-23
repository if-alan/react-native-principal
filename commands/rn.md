---
name: rn
description: Principal React Native Engineer entry point. Routes to /rn-implement, /rn-docs, /rn-scaffold, or /rn-radar. Use when starting any React Native / Expo task and you are not sure which command to run.
category: workflow
usage: /rn [implement|docs|scaffold|radar|merge] [arguments]
personas: [principal-rn-engineer]
---

# /rn

Thin router. The Principal React Native Engineer orchestrator lives in `agents/rn-principal.md`. This command selects a workflow and then **follows that command file exactly**. A plain change request has no command file: the orchestrator implements it directly.

---

## Parse

`$ARGUMENTS` first token:

| Token | Action |
|-------|--------|
| `implement`, `fix`, or `triage` | Follow `commands/rn-implement.md` with the rest of `$ARGUMENTS` |
| `docs` or `document` | Follow `commands/rn-docs.md` with the rest of `$ARGUMENTS` |
| `scaffold` or `new` | Follow `commands/rn-scaffold.md` with the rest of `$ARGUMENTS` |
| `radar` or `stack` | Follow `commands/rn-radar.md` with the rest of `$ARGUMENTS` |
| `merge` | Follow `commands/rn-docs.md` with `--merge` plus the rest of `$ARGUMENTS` |
| *(empty or unrecognized)* | Load `agents/rn-principal.md` and apply its Route table to the full `$ARGUMENTS` (or the user's latest message) |

If the first token is a known subcommand, strip it before passing arguments downstream.

---

## Always

1. Confirm `react-native` in `package.json`, or the user asked to greenfield a new RN app.
2. Load `agents/rn-principal.md` constraints (smallest focused diff, triage before code when `/rn-implement` runs, memories, verify with the repo's own scripts, no auto-adopt radar).
3. Announce `Routing to /rn-<name>` in one line, then execute that command file. For a plain change request, announce `Implementing directly` instead.

Do not re-implement triage/docs/scaffold/radar logic here.

$ARGUMENTS
