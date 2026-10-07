# Architecture: Layer-First

Conventions for organising a React Native codebase by technical role (layer) rather than business domain.

## When to use

- Apps with ≤10 screens or a single primary domain
- Early-stage projects where feature boundaries are still unclear
- Small teams (1–3 engineers) where cross-feature coordination overhead is low
- Brownfield apps that already have this layout; maintain consistency before migrating

## Canonical shape

```
src/
  app/                  ← Expo Router root; or screens/ for React Navigation
  screens/              ← screen components (React Navigation only)
  components/           ← shared and screen-specific UI
  hooks/                ← custom hooks (queries, mutations, business logic)
  store/                ← Zustand store root
  lib/
    api/                ← typed API client(s); returns domain models
    utils/              ← pure utility functions
  types/                ← shared TypeScript types
  constants/
  assets/
```

## Layer responsibilities

| Layer | Owns | Must not |
|-------|------|---------|
| `app/` / `screens/` | Route composition, layout assembly | Contain business logic or fetch calls |
| `components/` | Reusable UI | Hold server state; import from `hooks/` only for callbacks |
| `hooks/` | Queries, mutations, derived state, navigation side effects | Render JSX |
| `store/` | Client-only UI state | Cache server responses |
| `lib/api/` | Network requests, response mapping | Know about screens or components |
| `lib/utils/` | Pure functions | Have side effects or import RN |

## Dependency direction

```
app/ → screens/ → components/ → hooks/ → lib/ → types/
                               ↘ store/
```

Allowed: outer layers import inner. Forbidden: inner layers import outer. Circular imports are always wrong.

## When layer-first grows painful

Signs that the layout is fighting you:

- A feature's screen, components, and hooks are spread across 3+ directories and hard to locate together
- A pull request for a new feature touches files in every top-level folder
- Two features share a component that only makes sense in one context

When two or more of these apply, consider migrating to feature-first. The migration path is additive: create a `features/` directory and move one domain at a time; both layouts can coexist temporarily under a single `src/`.

## Screens

Same rule as in feature-first: screens are thin. The layer-first variant is stricter because there is no per-feature boundary to enforce this naturally.

```tsx
// screens/OrderDetailScreen.tsx
export function OrderDetailScreen({ orderId }: { orderId: string }) {
  const { data: order, isLoading, error } = useOrder(orderId);

  if (isLoading) return <LoadingState />;
  if (error || !order) return <ErrorState error={error} />;
  return <OrderDetailView order={order} />;
}
```

## Hooks

Each hook encapsulates one server-state concern or one piece of business behaviour. Returning the TanStack Query result directly is fine; wrap it only when mapping to a domain shape.

```ts
// hooks/useOrder.ts
export function useOrder(id: string) {
  return useQuery({
    queryKey: ['orders', id],
    queryFn: () => api.orders.getById(id),
    staleTime: 30_000,
  });
}
```

## Zustand store in layer-first

Because there are no feature slices, keep the store flat and split by concern using `create` subscriptions or the Zustand `slices` pattern.

```ts
// store/index.ts
export const useAppStore = create<AppState>()(
  persist(
    (...args) => ({
      ...createAuthSlice(...args),
      ...createCartSlice(...args),
    }),
    { name: 'app-store', storage: createMMKVStorage() }
  )
);
```

## Common mistakes

| Mistake | Fix |
|---------|-----|
| Screen calls `fetch` directly | Extract to a hook in `hooks/` |
| `components/` has business logic | Move to `hooks/` or `lib/utils/` |
| `hooks/` imports from `screens/` | Reverse the direction: screens import hooks |
| `lib/api/` returns raw JSON | Return mapped domain models; isolate API churn behind the client boundary |
| 50+ files in `hooks/` | Strong signal to migrate to feature-first |
