---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /rn-docs
---

# Engineering Standards

> Question: What rules must I follow when writing code in this project?
> Audience: Every engineer (human or AI) contributing to this repo.
> Authority: This file is the single source of best standard. In conflicts with the skill files, this file wins for this project.
> Update trigger: Team decision to adopt a new pattern, deprecate an old one, or document an intentional deviation.

## TypeScript

- Strict mode is required. `"strict": true` in `tsconfig.json`.
- No `any` without an explanatory comment.
- Explicit return types on all exported functions and hooks.
- `noUncheckedIndexedAccess: true` — always validate array / object access.

## Naming

- Files: `PascalCase` for components and screens, `camelCase` for hooks, utilities, and stores.
- Components: `PascalCase`.
- Hooks: `use` prefix, camelCase. E.g. `useOrder`, `useSignIn`.
- Types and interfaces: `PascalCase`. No `I` prefix.
- Constants: `SCREAMING_SNAKE_CASE` for module-level constants; `camelCase` for local consts.
- testIDs: `kebab-case`. E.g. `sign-in-button`.

## File layout

```
features/<name>/
  screens/
  components/      ← UI scoped to this feature
  hooks/           ← queries, mutations, business logic
  types.ts
```

Or for layer-first:

```
src/
  screens/ | app/
  components/
  hooks/
  store/
  lib/api/
  types/
```

One component per file. Files stay under 200 lines as a signal. No barrel files (`index.ts` re-exports).

## State

- Server state → TanStack Query. Never store API responses in Zustand.
- Client/UI state → Zustand. One store root; split by slice.
- Form state → React Hook Form + Zod.
- Animation values → `useSharedValue` from Reanimated.
- Never `useState` for animation values.

## Error handling

- All API and native errors are mapped to typed domain errors before reaching the UI layer.
- User-facing messages are safe and human-readable. No raw exception messages, no stack traces.
- Log errors to {{CRASH_REPORTER}} with context. Do not swallow exceptions.
- TanStack Query `onError` for mutation side effects; `useQueryErrorResetBoundary` for boundaries.

## Components

- Function components only. No class components.
- Props interface defined in the same file as the component.
- `React.memo` only with a measured re-render problem.
- No prop drilling beyond two levels — hoist to a hook or Zustand selector.
- Shared/design-system components are stateless (props in, UI out).

## Screens

- Screens are thin. No `fetch` calls, no multi-step business logic.
- One hook call per screen segment concern: `useOrder`, `useDeleteOrder`, etc.
- Navigation is triggered from a hook callback, not from inside `useEffect`.

## Animation and gestures

- Animate only `transform` and `opacity`. Never layout properties.
- Worklets: every function called in `useAnimatedStyle` carries the `'worklet'` directive.
- Gesture composition uses Gesture Handler's Composed gestures, not `onStartShouldSetResponder`.

## Lists

Preference order: LegendList → FlashList → FlatList → ScrollView (static only).
Never `ScrollView` for lists of dynamic length.

## Imports

- Absolute imports via `@/` alias (configured in tsconfig paths + metro config).
- No relative imports that traverse more than one directory level (`../../`).
- Named exports for components; default exports only for Expo Router `app/` route files.

## Testing

- Unit: Jest 30 + React Native Testing Library. Query by role / label / text first.
- E2E: Maestro. One flow per critical user journey.
- testIDs use `kebab-case` and are present on all interactive E2E targets.
- Coverage thresholds: 70% branches, 70% functions, 70% lines on business logic modules.

## Quality gates (run on every PR)

```bash
biome check --diagnostic-level=error
expo lint
tsc --noEmit
jest --coverage --ci
```

## Forbidden patterns

| Pattern | Status | Replacement |
|---------|--------|-------------|
| Legacy Architecture / Bridge | BLOCKED | New Architecture (SDK ≥55) |
| `react-test-renderer` | BLOCKED | React Native Testing Library |
| `AsyncStorage` (new usage) | AVOID | MMKV or expo-secure-store |
| `any` without comment | AVOID | Explicit type or `unknown` |
| Barrel files (`index.ts` re-exports) | AVOID | Direct named imports |
| `GlobalScope` | N/A RN | — |

Intentional departures from these rules live in `docs/MEMORIES.md` (`type: deliberate-deviation`, `status: confirmed`). Do not duplicate them here.
