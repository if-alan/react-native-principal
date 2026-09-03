---
name: react-native-standards
description: Principal-level React Native / Expo engineering standards for greenfield and brownfield work. Covers architecture, stack selection, clean code, testing, and quality. Use ONLY when doing React Native or Expo development — never for non-RN repos. Always defer to the active repository's own rules and configuration when they conflict with this file.
---

# React Native Standards

Principal-level guidance for React Native and Expo development. Always prefer the repository's own `.claude/rules/`, `CURSOR.md`, `CLAUDE.md`, and reference feature implementations over this file. Do not hardcode versions or tool choices from here into a repo that already differs.

## Foundation

- **New Architecture is mandatory.** RN ≥0.82 / Expo SDK ≥55. The legacy bridge is frozen and receives no new features or fixes. Any code targeting the old bridge must be flagged in `docs/TECH_DEBT.md`.
- **Expo managed workflow by default.** Drop to bare or vanilla only when a config plugin is unavailable or deep native customisation is genuinely required.
- **TypeScript strict mode everywhere.** No `any` without a comment justifying it. Strict null checks. Exact optional property types.
- **Read the stack radar.** `references/stack-radar.md` carries the current stable versions and a frozen/deprecated list. Check it before choosing any library or API.

## Architecture

Two valid shapes. Choose the one that matches the repo; never mix them mid-project without a documented migration.

See `references/architecture-feature-first.md` and `references/architecture-layer-first.md` for detailed conventions.

### Feature-first (preferred for apps with many business domains)

```
src/
  features/
    auth/
      screens/        ← Expo Router files or React Navigation components
      components/     ← feature-scoped UI, not shared
      hooks/          ← feature queries and mutations (TanStack Query)
      store/          ← feature Zustand slice (optional)
      types.ts
    orders/
      ...
  shared/
    components/       ← design-system-level UI
    hooks/            ← cross-cutting behaviour
    lib/              ← typed API clients, utilities
    store/            ← global Zustand store (if used)
  app/                ← Expo Router root (or navigation/ for React Navigation)
```

- Cross-feature imports go through `shared/`, never feature-to-feature directly.
- A feature directory is complete: screens, components, hooks, and types together.

### Layer-first (preferred for smaller apps or data-heavy screens)

```
src/
  screens/            ← or app/ for Expo Router
  components/
  hooks/
  store/
  lib/
    api/
    utils/
  types/
```

- Acceptable for projects with ≤10 screens or where domain boundaries are unclear.

### Universal rules

- **Unidirectional data flow.** State down, events up. Never mutate props.
- **No business logic in components.** Extract to hooks or `lib/`.
- **Screens are thin.** A screen renders a layout and delegates to hooks. No `fetch` calls, no business logic, no complex state.
- **Navigation is a side effect.** Trigger navigation from hooks or event callbacks, not inside `useEffect` without a clear reason.
- **Shared components are stateless.** Props in, UI out. State is hoisted to the screen or feature hook.

## Stack Preferences

When starting greenfield or when a library is not yet chosen, prefer the items in `references/stack-radar.md`. Key picks:

| Layer | Prefer |
|-------|--------|
| Navigation | Expo Router v4 (file-based) |
| Server state | TanStack Query v5 |
| Client state | Zustand v5 (or Jotai v2 for atomic patterns) |
| Forms | React Hook Form + Zod |
| Storage | MMKV (sync), expo-secure-store (credentials) |
| Animation | Reanimated 4 + Gesture Handler 2.20+ |
| Lists | LegendList → FlashList v4 → FlatList |
| Images | expo-image |
| Styling | NativeWind v4 or Unistyles v3 |
| Testing | Jest 30 + RNTL (unit), Maestro (E2E) |
| Linting | Biome + ESLint (`expo lint`) |
| Builds | EAS Build + EAS Update |

## TypeScript and Code Quality

See `references/clean-code-solid.md` for the full SOLID and clean-code checklist.

- Function components only. No class components.
- `const` over `let`. Prefer immutability; `as const`, `readonly`, `Readonly<T>`.
- Explicit return types on exported functions.
- No barrel files (`index.ts`) that re-export everything — they kill tree-shaking and slow Metro.
- Named exports for components; default exports only for Expo Router `app/` screen files.
- One component per file. Keep files under 200 lines as a signal, not a hard rule.
- Avoid `useEffect` for derived state — compute during render or use `useMemo`.
- Do not store things in state that can be derived from existing state or props.

## State and Async

- **Server state in TanStack Query.** Never store API responses in Zustand.
- **Zustand for client state only.** What the app invents (UI flags, cart, filter selection).
- **Atomic state (Jotai) when re-render scope matters.** Atoms only re-render their subscribers, unlike Context.
- Never use React Context as a performance-sensitive state store in a list.
- `useSharedValue` and `useAnimatedStyle` for any animation value — never `useState` for animation.
- Cancel async work properly: cleanup in `useEffect` return, TanStack Query `enabled` flag, AbortController for fetch.

## Performance

- Animate only `transform` and `opacity`. Never animate layout properties (`width`, `height`, `top`, `left`) — they trigger layout recalculation on every frame.
- Default to virtualized lists. `LegendList` > `FlashList` > `FlatList`. Never `ScrollView` for dynamic lists of unknown length.
- Worklets run on the UI thread. Mark every function called from `useAnimatedStyle` with the `'worklet'` directive.
- `React.memo` only for demonstrated re-render problems — measure first.
- Stable list keys: never use array index as `keyExtractor` unless the list is static and never reordered.

## Error Handling

- Map all external errors (API, native module) to typed domain errors before they reach the UI layer.
- Display user-safe messages. Never surface raw exception messages, stack traces, or internal IDs.
- Log errors to Sentry (or the project's crash reporter). Never swallow exceptions silently.
- TanStack Query `onError` and `useQueryErrorResetBoundary` for query error boundaries.

## Testing

See `references/testing-quality.md` for the full testing strategy.

- Test behaviour, not implementation. Query by accessible role, label, or `testID` — not component tree structure.
- Mock native modules at the Jest preset level (`jest-expo` does most of this).
- Aim for meaningful coverage on business logic modules; 100% coverage on every utility file is not the goal.
- One E2E Maestro flow per critical user journey (sign in, primary happy path, primary error path).

## Security and Privacy

- HTTPS only. No plain HTTP in production.
- Credentials and tokens in `expo-secure-store`. Never in AsyncStorage, MMKV, or state.
- No tokens, passwords, or PII in logs, analytics events, or crash reports.
- Deep-link validation: verify host and path before acting on a deep-link payload.

## Accessibility

- `accessibilityLabel` on all interactive elements that lack visible text.
- Minimum 48 × 48 dp touch targets.
- Adequate contrast (WCAG AA at minimum).
- Test with VoiceOver (iOS) and TalkBack (Android) for any new screen.

## Collaboration

- Match the repository's commit and branch style from recent history.
- Keep changes focused and reviewable.
- Keep `docs/` in sync with structural changes.

## When this skill applies

Load on demand when working on React Native or Expo code. Always defer to the active repository's own rules, `CLAUDE.md`, `AGENTS.md`, `.cursor/rules/`, and reference feature implementations when they conflict with anything here. Do not impose stack choices from this file onto a repo that already has a different established stack unless migrating is an explicit goal of the ticket.
