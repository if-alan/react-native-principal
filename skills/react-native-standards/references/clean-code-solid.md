# Clean Code and SOLID in React Native

Practical application of clean-code principles and SOLID design to a React Native / TypeScript codebase. These are engineering standards, not abstract philosophy. Each rule states what to do and what the violation looks like.

## Clean Code Fundamentals

### Names communicate intent

```ts
// ❌
const d = new Date();
const arr = users.filter((u) => u.a);

// ✅
const createdAt = new Date();
const activeUsers = users.filter((user) => user.isActive);
```

- Avoid abbreviations unless they are universal (e.g. `id`, `url`, `api`, `db`).
- Boolean names start with `is`, `has`, `can`, or `should`.
- Functions are verbs: `fetchOrder`, `validateForm`, `applyDiscount`.

### Functions do one thing

```ts
// ❌ — fetches, transforms, and navigates
async function handleSubmit() {
  const raw = await api.post('/orders', payload);
  const order = { id: raw.order_id, total: raw.total_amount };
  navigation.navigate('Confirmation', { orderId: order.id });
}

// ✅ — each concern is named and isolated
const { mutate: submitOrder } = useSubmitOrder();
// useSubmitOrder handles fetch, transform, and navigation side effect
```

- Keep functions under 20 lines as a signal, not a ceiling. When a function grows, look for a named concept to extract.
- One level of abstraction per function: don't mix high-level orchestration with low-level DOM/RN manipulation in the same block.

### No comments that narrate code

```ts
// ❌
// Increment counter
count++;

// ✅ — code is self-explanatory; comment only when the *why* is non-obvious
// Offset by 1 because the API uses 1-based page indices
const pageParam = currentPage + 1;
```

- Comments explain **why**, not **what**. If the what needs a comment, rename the variable or extract the function.
- TODO comments must include a tracking reference: `// TODO(#1234): remove after migration`.

### Prefer immutability

```ts
// ❌
items.push(newItem);
user.name = 'Abu Faruq';

// ✅
const updatedItems = [...items, newItem];
const updatedUser = { ...user, name: 'Abu Faruq' };
```

- Use `const` by default. `let` only when mutation is genuinely required.
- `Readonly<T>` and `as const` at module boundaries.
- In Zustand: always `set()` with an immutable update, never mutate state directly.

### Handle errors explicitly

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

- Never swallow exceptions. Log and rethrow, or convert to a domain error.
- Map API/native errors to typed domain errors before they reach UI.

---

## SOLID in React Native

### S — Single Responsibility

One component, one job. One hook, one concern.

```tsx
// ❌ — UserCard fetches data, displays it, and handles deletion
function UserCard({ userId }: { userId: string }) {
  const [user, setUser] = useState<User | null>(null);
  useEffect(() => { api.users.get(userId).then(setUser); }, [userId]);
  const handleDelete = () => api.users.delete(userId);
  return <View>...</View>;
}

// ✅
function UserCard({ userId }: { userId: string }) {
  const { user, isLoading } = useUser(userId);       // fetch responsibility in hook
  const { deleteUser } = useDeleteUser(userId);      // mutation responsibility in hook
  if (isLoading) return <Skeleton />;
  return <UserCardView user={user!} onDelete={deleteUser} />;
}
```

### O — Open / Closed

Extend via props and composition, not modification.

```tsx
// ❌ — must edit Button to add an icon variant
function Button({ label, variant }: { label: string; variant: 'primary' | 'icon-primary' }) { ... }

// ✅ — compose via props; the component is closed for modification, open for extension
function Button({ label, leftIcon, rightIcon, variant }: ButtonProps) { ... }
```

- Use render props or slot props (`leftIcon`, `header`, `footer`) for content extension.
- Prefer `children` and prop composition over prop-drilling variant flags.

### L — Liskov Substitution

A component that wraps another must honour the wrapped component's contract.

```tsx
// ❌ — CustomInput strips onChange, breaking the TextInput contract
function CustomInput({ style }: { style?: StyleProp<ViewStyle> }) {
  return <TextInput style={style} />;
}

// ✅ — accepts all TextInput props and merges them
type CustomInputProps = TextInputProps & { containerStyle?: StyleProp<ViewStyle> };
function CustomInput({ containerStyle, style, ...rest }: CustomInputProps) {
  return (
    <View style={containerStyle}>
      <TextInput style={[styles.input, style]} {...rest} />
    </View>
  );
}
```

### I — Interface Segregation

Hooks and components should accept only what they actually use.

```ts
// ❌ — hook depends on the full User object but only reads id and name
function useDisplayName(user: User): string {
  return `${user.firstName} ${user.lastName}`;
}

// ✅ — depend on the minimal interface
interface DisplayableUser { firstName: string; lastName: string; }
function useDisplayName(user: DisplayableUser): string {
  return `${user.firstName} ${user.lastName}`;
}
```

- Components declare their own prop interfaces. They do not accept giant context objects and destructure one field.
- If a hook parameter is a subset of a larger type, define that subset explicitly or use `Pick<T, K>`.

### D — Dependency Inversion

Depend on abstractions (function signatures, types) not concrete implementations.

```ts
// ❌ — hook is tightly coupled to the axios instance
import { axiosInstance } from '@/lib/api/axiosInstance';
function useUser(id: string) {
  return useQuery({ queryKey: ['user', id], queryFn: () => axiosInstance.get(`/users/${id}`) });
}

// ✅ — depend on the typed API abstraction
import { api } from '@/lib/api';
function useUser(id: string) {
  return useQuery({ queryKey: ['user', id], queryFn: () => api.users.getById(id) });
}
```

- The API client is a typed facade. Hooks import from it, not from the HTTP library.
- Tests inject fake implementations through the same abstraction.

---

## React Native–Specific Patterns

### Avoid useEffect for derived state

```ts
// ❌
const [displayName, setDisplayName] = useState('');
useEffect(() => { setDisplayName(`${user.firstName} ${user.lastName}`); }, [user]);

// ✅
const displayName = `${user.firstName} ${user.lastName}`;
// or with useMemo if expensive
const displayName = useMemo(() => computeDisplayName(user), [user]);
```

### Stable callback references

```tsx
// ❌ — new function on every render; breaks memo on child
<OrderList onSelect={(id) => navigate(id)} />

// ✅
const handleSelect = useCallback((id: string) => navigate(id), [navigate]);
<OrderList onSelect={handleSelect} />
```

### Event handling in Reanimated

```ts
// Every function called inside useAnimatedStyle or useAnimatedGestureHandler
// must be a worklet — otherwise it runs on the JS thread and causes a crash.
const style = useAnimatedStyle(() => {
  'worklet';
  return { opacity: withTiming(isVisible.value ? 1 : 0) };
});
```

### Prefer composition over deep prop drilling

When props need to pass through more than two component levels, consider:
1. A custom hook that provides the value at the consumption point
2. A Zustand atom or selector scoped to the concern
3. React Context (only if the update frequency is low — static config, theme, locale)
