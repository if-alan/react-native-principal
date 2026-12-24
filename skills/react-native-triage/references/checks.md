# Checks

`/rn-implement` Step 3, run by `rn-implementer` (or by the session itself in inline mode). Both normal and `--post-impl` runs use it.

## Find the commands

1. **Package manager**: the `packageManager` field in `package.json`, else the lockfile (`package-lock.json` npm, `yarn.lock` yarn, `pnpm-lock.yaml` pnpm, `bun.lock` or `bun.lockb` bun). In a monorepo, both can sit at the workspace root.
2. **Scripts**: read `scripts` in the project's `package.json` and run the lint, type, format-check, and unit-test scripts that exist there. Never invent one: some apps have `typecheck`, `lint`, `test`, and `test:ci`; others only `lint` and `test`. Add any check command a repo rule names.
3. **No type script**, but `tsconfig.json` and a local `node_modules/.bin/tsc` exist → run `node_modules/.bin/tsc --noEmit`.

Read a script's body before you run it:

- It rewrites files (`--fix`, `--write`) → run the same local tool on the same paths without that flag.
- It watches (`jest --watch`, `--watchAll`) → use the CI variant if there is one, else the local Jest with `--watchAll=false`.
- It needs a device or a native or cloud build (Maestro, Detox, `ios`, `android`, EAS) → not a check here.
- `expo lint` sets up and installs ESLint when the repo has no ESLint config → run it only when a config exists.

Never install dependencies, and never let a runner download one: use the script or `node_modules/.bin`, not `npx` or `dlx`. Missing dependencies → `not run (dependencies not installed)`.

## Scope them

- Lint and format: the changed files, when the tool accepts paths; else the whole script.
- Tests: `jest --findRelatedTests <changed files>`, which also runs the tests of files that import them. Run the whole suite when the change touches Jest, Babel, or TypeScript config, dependencies, or shared test setup.
- Types: always the whole project.

## Record the results

Record every command in `check_results` as one of:

- `pass`
- `fail (this change)`: fix it inside `SCOPE_IN` and run the check again; a fix that needs more → stop and ask (triage **Escape hatch**). With `--post-impl`, do not edit: leave it for the critic.
- `fail (pre-existing: <evidence>)`: only with evidence, else it is `fail (this change)`.
  - Lint: neither the failing file nor the lint config is touched by this change.
  - Types or tests: the same failure on the base SHA, or the user confirms it. Check the base in a temporary `git worktree add --detach <temp dir outside the repo> <base SHA>` with this checkout's `node_modules` symlinked in. That is valid only when `package.json` and the lockfile are the same in both. Afterwards remove the symlink, then `git worktree remove` the folder.
- `not run (<reason>)`: ask the user to run it and share the result, or to accept the gap. With `--post-impl` or in auto mode, only record it.

**Native changes** (`ios/`, `android/`, `Podfile`, config plugins or permissions in `app.json` / `app.config.*`, a dependency with native code): lint, types, and Jest do not cover them. Add one entry, `native build (iOS)` / `native build (Android)`, for each platform the change affects. It is `not run (<native files>; no build was made)` unless you really built and ran that platform.

With a design link, the Checks end with **Compare after implementation** in `design-source.md` (same folder as this file): read it now and follow it.
