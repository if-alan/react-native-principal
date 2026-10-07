# Clean Code and SOLID in React Native

Project-specific rules on top of standard clean-code practice (intent-revealing names, small single-purpose functions, comments explain *why*, immutable updates). Each rule states what to do and what the violation looks like.

## Conventions

- Boolean names start with `is`, `has`, `can`, or `should`. Only functions that call hooks are named `use*`.
- TODO comments carry a tracking reference: `// TODO(#1234): remove after migration`.
- Zustand updates always go through `set()` with a new object; never mutate state in place.

## Errors are mapped, never swallowed

```ts
// ❌
try {
  await api.orders.submit(payload);
} catch {
  // ignored
}

// ✅
try {
  await api.orders.submit(payload);
} catch (err) {
  Sentry.captureException(err);
  throw new OrderSubmissionError('Failed to submit order', { cause: err });
}
```

Map API/native errors to typed domain errors at the API boundary so UI only handles known error types.

## S — One component, one job

```tsx
// ❌ — fetches, holds server state in useState, and mutates
function UserCard({ userId }: { userId: string }) {
  const [user, setUser] = useState<User | null>(null);
  useEffect(() => { api.users.get(userId).then(setUser); }, [userId]);
  return <View>...</View>;
}

// ✅ — data and mutation in hooks, rendering in a view
function UserCard({ userId }: { userId: string }) {
  const { data: user, isLoading } = useUser(userId);
  const { mutate: deleteUser } = useDeleteUser(userId);
  if (isLoading) return <Skeleton />;
  if (!user) return <EmptyState />;
  return <UserCardView user={user} onDelete={deleteUser} />;
}
```

## O — Extend through slots, not variant flags

Prefer `leftIcon`, `header`, `footer`, and `children` over growing unions like `variant: 'primary' | 'icon-primary'`.

## L — Wrappers honour the wrapped contract

```tsx
// ❌ — drops every TextInput prop except style
function CustomInput({ style }: { style?: StyleProp<TextStyle> }) {
  return <TextInput style={style} />;
}

// ✅
type CustomInputProps = TextInputProps & { containerStyle?: StyleProp<ViewStyle> };
function CustomInput({ containerStyle, style, ...rest }: CustomInputProps) {
  return (
    <View style={containerStyle}>
      <TextInput style={[styles.input, style]} {...rest} />
    </View>
  );
}
```

## I — Depend on the minimal shape

```ts
// ❌ — requires a full User but only reads two fields
function formatDisplayName(user: User): string { ... }

// ✅
function formatDisplayName(user: Pick<User, 'firstName' | 'lastName'>): string {
  return `${user.firstName} ${user.lastName}`;
}
```

Components declare their own prop interfaces; they do not take a large context object to read one field.

## D — Hooks depend on the typed API facade

```ts
// ❌ — coupled to the HTTP library
import { axiosInstance } from '@/lib/api/axiosInstance';
const useUser = (id: string) =>
  useQuery({ queryKey: ['user', id], queryFn: () => axiosInstance.get(`/users/${id}`) });

// ✅ — typed facade returns domain models; tests swap the implementation behind it
import { api } from '@/lib/api';
const useUser = (id: string) =>
  useQuery({ queryKey: ['user', id], queryFn: () => api.users.getById(id) });
```

## React Native patterns

**Derived state is computed, not synced.**

```ts
// ❌
const [displayName, setDisplayName] = useState('');
useEffect(() => { setDisplayName(formatDisplayName(user)); }, [user]);

// ✅
const displayName = formatDisplayName(user);
```

**Memoization.** With React Compiler enabled, write plain callbacks and values. Without it, add `useCallback` / `React.memo` only where a profiled re-render problem exists.

**Worklets.** Callbacks passed to `useAnimatedStyle`, `useDerivedValue`, and Gesture Handler `Gesture.*()` builders are workletized automatically. Custom helpers they call must declare `'worklet'`, or the UI thread throws.

```ts
function clampOpacity(value: number): number {
  'worklet';
  return Math.min(1, Math.max(0, value));
}

const style = useAnimatedStyle(() => ({ opacity: clampOpacity(progress.value) }));
```

**Prop drilling beyond two levels.** Prefer, in order: a hook at the consumption point, a scoped Zustand selector, then React Context (only for low-frequency values such as theme, locale, or static config).
