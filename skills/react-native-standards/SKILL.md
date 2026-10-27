---
name: react-native-standards
description: Principal-level React Native / Expo engineering standards for greenfield and brownfield work. Covers architecture, stack selection, clean code, testing, and quality. Use ONLY when doing React Native or Expo development — never for non-RN repos. Always defer to the active repository's own rules and configuration when they conflict with this file.
---

# React Native Standards

**Precedence:** these beat this file, in order: the repo's `AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, `.claude/rules/`, and reference feature implementations; then `confirmed` memories on this docs branch; then existing project docs from `{docs_dir}` (`TECH.md` project rules, `STRUCTURE.md`, `PRODUCT.md`, in-scope `FEATURE.md`, and the limits in `TECH_DEBT.md`). The Stack section of `TECH.md` is inventory, not extra rules. `{docs_dir}` comes from `react-native-docs/scripts/rn-docs-dir.sh`. Read those files when they exist (`react-native-docs/SKILL.md`, Working standard). If the standard set is absent and he declines creating it, the other app docs named in that section beat this file for the session. A missing file does not block the work and does not invent a rule. Do not impose stack choices from here onto an established repo unless migration is an explicit goal of the ticket.

## Non-negotiables

- **New Architecture only.** The legacy bridge is removed; flag any code depending on it in `{docs_dir}/TECH_DEBT.md`.
- **TypeScript strict.** `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`. No `any` without a justifying comment; no `!` non-null assertions to silence types.
- **No frozen or deprecated API** from the radar's Frozen / Deprecated table.
- **Server state lives in TanStack Query.** Never copy API responses into Zustand/Jotai/Context.
- **Credentials and tokens only in `expo-secure-store`.** Never AsyncStorage, MMKV, or state.
- **No tokens, passwords, or PII** in logs, analytics events, or crash reports.
- **HTTPS only** in production. Validate deep-link host and path before acting on the payload.
- **Screens are thin.** No `fetch`, business logic, or multi-step async inline; delegate to hooks.
- **External errors are mapped to typed domain errors** before reaching UI. Show user-safe messages; never swallow exceptions.
- **Dynamic lists are virtualized.** Never `ScrollView` for lists of unknown length.
- **Animate only `transform` and `opacity`** with Reanimated shared values — never `useState` for animation values.
- **Accessibility:** `accessibilityLabel` on interactive elements without visible text, ≥44pt (iOS) / 48dp (Android) touch targets, WCAG AA contrast.

## Architecture choice

- **Feature-first** (`src/features/<domain>/` + `src/shared/`) for ≥3 distinct business domains or multiple squads.
- **Layer-first** (`components/`, `hooks/`, `store/`, `lib/`) for ≤10 screens or unclear domain boundaries.
- Match the repo's existing shape. Never mix the two without a documented, incremental migration.
- Read the matching reference before scaffolding or moving files.

## Stack defaults

Use for greenfield or when a layer has no established library yet. **Versions and the frozen list live only in `references/stack-radar.md`** — check it before adding any dependency.

| Layer | Prefer |
|-------|--------|
| Framework | Expo managed workflow (bare only when a config plugin is missing) |
| Navigation | Expo Router |
| Server / client state | TanStack Query / Zustand (Jotai for atomic patterns) |
| Forms | React Hook Form + Zod |
| Storage | MMKV (sync KV), expo-secure-store (credentials) |
| Animation | Reanimated + Gesture Handler |
| Lists | LegendList, then FlashList, then FlatList |
| Images | expo-image |
| Styling | NativeWind or Unistyles |
| Testing | Jest + RNTL (unit/integration), Maestro (E2E) |
| Lint / format | Biome + `expo lint` |
| Builds | EAS Build + EAS Update |

## Code rules

- Function components only. Unidirectional data flow; never mutate props or state.
- Named exports; default exports only for Expo Router `app/` route files.
- No re-export-everything barrel `index.ts` files — they bloat the Metro graph, slow startup, and invite circular imports.
- Explicit return types on exported functions. `const`, `readonly`, and `as const` at module boundaries.
- One component per file; ~200 lines is a signal to split, not a hard limit.
- Shared components are stateless: props in, UI out.
- No `useEffect` for derived state — compute during render (or `useMemo` if expensive).
- Navigate from event handlers or mutation callbacks, not from `useEffect` without a clear reason.
- Cancel async work: `useEffect` cleanup, TanStack `enabled`, `AbortController` / query `signal`.

## State and errors

- Zustand holds only client-invented state (UI flags, cart, filters). Use Jotai when re-render scope matters; Context only for low-frequency values (theme, locale, config).
- Query errors: global reporting via `new QueryCache({ onError })`, local recovery via `QueryErrorResetBoundary` + an error boundary. Mutations may use `onError`. (`useQuery` has no `onError` in v5.)
- Report to Sentry (or the repo's crash reporter) with PII scrubbed.

## Performance

- Measure before `React.memo` / `useCallback` / `useMemo`. With React Compiler enabled, do not add manual memoization.
- Stable list keys from data IDs; array index only for static, never-reordered lists.
- Custom helpers called from inside worklet callbacks need the `'worklet'` directive; callbacks passed to Reanimated hooks are workletized automatically.

## Testing

- Test behaviour, not implementation. Query by role, then label, then text; `testID` last.
- `jest-expo` preset mocks most native modules; add manual mocks only for the rest.
- Meaningful coverage on business logic, not 100% on utilities.
- One Maestro flow per critical journey: sign in, primary happy path, primary error path.

## References

| File | Read when |
|------|-----------|
| `references/stack-radar.md` | Choosing or upgrading any library; checking versions or frozen APIs |
| `references/architecture-feature-first.md` | Repo is or will be feature-first |
| `references/architecture-layer-first.md` | Repo is or will be layer-first |
| `references/clean-code-solid.md` | Reviewing or designing components, hooks, API clients, error mapping |
| `references/testing-quality.md` | Writing tests, Jest/Biome/TS config, CI or git hooks |
