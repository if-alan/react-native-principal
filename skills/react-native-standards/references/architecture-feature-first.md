# Architecture: Feature-First

Conventions for organising a React Native codebase by business domain (feature) rather than technical layer.

## When to use

- Apps with 3 or more clearly distinct business domains (auth, orders, profile, notifications…)
- Teams with multiple feature squads working in parallel
- Repos where a layer-first layout has already become a source of merge conflicts

## Canonical shape

```
src/
  features/
    auth/
      screens/          ← Expo Router files OR React Navigation screens
      components/       ← UI used only within this feature
      hooks/            ← useAuthUser, useSignIn, useSignOut
      store/            ← Zustand slice scoped to this feature (optional)
      types.ts          ← feature-scoped types; no external imports except shared/
    orders/
      screens/
      components/
      hooks/
      types.ts
    notifications/
      ...
  shared/
    components/         ← Design-system / cross-feature UI (Button, Card, Modal)
    hooks/              ← Cross-cutting behaviour (usePermissions, useNetworkStatus)
    lib/
      api/              ← Typed API clients; returns domain models, not raw JSON
      utils/            ← Pure functions with no RN imports
    store/              ← Global Zustand store root (if not fully sliced per feature)
    types/              ← App-wide types (User, ApiError, Pagination)
  app/                  ← Expo Router root; or navigation/ for React Navigation
  constants/
  assets/
```

## Dependency rules

```
features/X  →  shared/           ✅ allowed
features/X  →  features/Y        ❌ never; route via shared/ or an event
shared/     →  features/X        ❌ never; shared must not depend on features
app/        →  features/X        ✅ navigation only (route params, lazy import)
```

Enforce with ESLint `import/no-restricted-paths` or a Biome custom rule targeting cross-feature imports.

## Screens

- Each screen file is a thin composition root: it reads route params, calls feature hooks, and renders layout.
- No `fetch`, no business logic, no multi-step async flows inline.
- Expo Router screen files live under `app/` but delegate immediately to a feature screen component. This preserves testability — the component is importable without the router.

```tsx
// app/(app)/orders/[id].tsx  ← router file
export { OrderDetailScreen as default } from '@/features/orders/screens/OrderDetailScreen';

// features/orders/screens/OrderDetailScreen.tsx  ← testable component
export function OrderDetailScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const { data: order, isLoading, error } = useOrder(id);
  // ...
}
```

## Feature hooks

- One hook per query or mutation.
- Hooks may return the TanStack Query result directly. Wrap it only when mapping to a domain shape (e.g. `{ order, isLoading, error }`); pick one style per repo.
- Side effects (navigation after mutation, analytics) live in the hook, not the component.

```ts
// features/orders/hooks/useSubmitOrder.ts
export function useSubmitOrder() {
  const queryClient = useQueryClient();
  const router = useRouter();

  return useMutation({
    mutationFn: api.orders.submit,
    onSuccess: (order) => {
      queryClient.invalidateQueries({ queryKey: ['orders'] });
      router.replace(`/orders/${order.id}/confirmation`);
    },
  });
}
```

## Feature-scoped Zustand slices

Use only for state that is not server-derived (server state belongs in TanStack Query).

```ts
// features/cart/store/cartSlice.ts
interface CartState {
  items: CartItem[];
  addItem: (item: CartItem) => void;
  clear: () => void;
}

export const useCartStore = create<CartState>((set) => ({
  items: [],
  addItem: (item) => set((s) => ({ items: [...s.items, item] })),
  clear: () => set({ items: [] }),
}));
```

## Common mistakes

| Mistake | Fix |
|---------|-----|
| `features/A` imports from `features/B` | Move shared type/component to `shared/` |
| Screen contains business logic | Extract to a feature hook |
| `shared/` imports a feature | The shared concern belongs in `shared/` or is a sign of a missing abstraction |
| Zustand used for API cache | Use TanStack Query; remove the API response from Zustand |
| Every hook in a `hooks/` folder at root | Colocate feature hooks under `features/<name>/hooks/` |
